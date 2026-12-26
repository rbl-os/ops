#include "mem_selftest.h"
#include "arena.h"
#include "heap.h"
#include "memmap.h"
#include "memutil.h"
#include "pmm.h"
#include "serial.h"
#include "vmm.h"

#define SELFTEST_PATTERN 0x1122334455667788ULL
#define SELFTEST_PATTERN_B 0xEEDDCCBBAA998877ULL
#define SELFTEST_ARENA_BYTES 4096

static int fail(const char *stage)
{
    serial_puts("RBOS_L2_SELFTEST_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    return -1;
}

static int test_memmap(void)
{
    const struct memmap_info *map = memmap_get();

    if (map == 0 || map->available_count == 0 || map->total_available == 0) {
        return fail("memmap");
    }

    serial_puts("RBOS_L2_MEMMAP_OK\n");
    serial_puts("RBOS_L2_MEMMAP_REGIONS=");
    serial_write_hex(map->available_count);
    serial_puts(" BYTES=");
    serial_write_hex(map->total_available);
    serial_puts("\n");

    return 0;
}

static int test_frames(void)
{
    uint64_t before = pmm_free_frames();
    uint64_t first = pmm_alloc_frame();
    uint64_t second = pmm_alloc_frame();

    if (first == 0 || second == 0 || first == second) {
        return fail("frame_alloc");
    }
    if ((first % PMM_PAGE_SIZE) != 0 || (second % PMM_PAGE_SIZE) != 0) {
        return fail("frame_align");
    }
    if (pmm_free_frames() != before - 2ULL) {
        return fail("frame_accounting");
    }
    if (pmm_frame_is_used(first) == 0 || pmm_frame_is_used(second) == 0) {
        return fail("frame_used");
    }

    if (pmm_free_frame(first) != 0) {
        return fail("frame_free");
    }
    if (pmm_free_frames() != before - 1ULL) {
        return fail("frame_free_accounting");
    }

    uint64_t reused = pmm_alloc_frame();
    if (reused == 0 || reused != first) {
        return fail("frame_reuse");
    }

    serial_puts("RBOS_L2_FRAME_ALLOC_OK\n");
    serial_puts("RBOS_L2_FRAME_REUSE_OK\n");
    return 0;
}

static int test_page_mapping(void)
{
    uint64_t frame_a = pmm_alloc_frame();
    uint64_t frame_b = pmm_alloc_frame();

    if (frame_a == 0 || frame_b == 0 || frame_a == frame_b) {
        return fail("page_frame");
    }

    uint64_t virt_a = VMM_VIRTUAL_BASE;
    uint64_t virt_b = VMM_VIRTUAL_BASE + VMM_PAGE_SIZE;

    if (vmm_map_page(virt_a, frame_a, VMM_FLAG_WRITABLE) != 0) {
        return fail("page_map_a");
    }
    if (vmm_map_page(virt_b, frame_b, VMM_FLAG_WRITABLE) != 0) {
        return fail("page_map_b");
    }

    volatile uint64_t *window_a = (volatile uint64_t *)(uintptr_t)virt_a;
    volatile uint64_t *window_b = (volatile uint64_t *)(uintptr_t)virt_b;
    *window_a = SELFTEST_PATTERN;
    *window_b = SELFTEST_PATTERN_B;

    if (*window_a != SELFTEST_PATTERN || *window_b != SELFTEST_PATTERN_B) {
        return fail("page_write");
    }

    uint64_t translated_a = 0;
    uint64_t translated_b = 0;
    if (vmm_translate(virt_a, &translated_a) == 0 || translated_a != frame_a) {
        return fail("page_translate_a");
    }
    if (vmm_translate(virt_b, &translated_b) == 0 || translated_b != frame_b) {
        return fail("page_translate_b");
    }

    serial_puts("RBOS_L2_PAGE_MAP_OK\n");

    if (vmm_unmap_page(virt_a) != 0) {
        return fail("page_unmap");
    }
    if (vmm_translate(virt_a, &translated_a) != 0) {
        return fail("page_unmap_translate");
    }
    if (*window_b != SELFTEST_PATTERN_B) {
        return fail("page_neighbor");
    }
    if (vmm_translate(virt_b, &translated_b) == 0 || translated_b != frame_b) {
        return fail("page_unmap_neighbor");
    }

    serial_puts("RBOS_L2_PAGE_UNMAP_OK\n");

    if (vmm_map_page(virt_a, frame_a, VMM_FLAG_WRITABLE) != 0) {
        return fail("page_remap");
    }
    if (*window_a != SELFTEST_PATTERN) {
        return fail("page_remap_data");
    }

    serial_puts("RBOS_L2_PAGE_REMAP_OK\n");

    if (vmm_unmap_page(virt_a) != 0 || vmm_unmap_page(virt_b) != 0) {
        return fail("page_cleanup");
    }

    return 0;
}

static int test_heap(void)
{
    unsigned char *first = (unsigned char *)kmalloc(64);
    unsigned char *second = (unsigned char *)kmalloc(128);

    if (first == 0 || second == 0 || first == second) {
        return fail("heap_alloc");
    }
    if ((((uintptr_t)first) % 16) != 0 || (((uintptr_t)second) % 16) != 0) {
        return fail("heap_align");
    }

    memset(first, 0xA5, 64);
    memset(second, 0x5A, 128);

    for (size_t index = 0; index < 64; ++index) {
        if (first[index] != 0xA5) {
            return fail("heap_write_first");
        }
    }
    for (size_t index = 0; index < 128; ++index) {
        if (second[index] != 0x5A) {
            return fail("heap_write_second");
        }
    }

    if (heap_used_bytes() < 192 || heap_free_space() == 0) {
        return fail("heap_accounting");
    }

    serial_puts("RBOS_L2_HEAP_OK\n");
    return 0;
}

static int test_arenas(void)
{
    struct fiber_arena *first = fiber_arena_create(0, SELFTEST_ARENA_BYTES);
    struct fiber_arena *second = fiber_arena_create(1, SELFTEST_ARENA_BYTES);

    if (first == 0 || second == 0 || first == second) {
        return fail("arena_create");
    }
    if (first->base == second->base) {
        return fail("arena_isolation");
    }

    unsigned char *block = (unsigned char *)fiber_arena_alloc(0, 100);
    if (block == 0) {
        return fail("arena_alloc");
    }

    uintptr_t first_address = (uintptr_t)block;
    memset(block, 0xC3, 100);

    unsigned char *other = (unsigned char *)fiber_arena_alloc(1, 50);
    if (other == 0 || (uintptr_t)other == first_address) {
        return fail("arena_independent");
    }
    if (fiber_arena_used(first) != 100) {
        return fail("arena_used");
    }

    if (fiber_arena_reset(0) != 0) {
        return fail("arena_reset");
    }
    if (fiber_arena_used(first) != 0 || first->resets != 1) {
        return fail("arena_reset_state");
    }

    unsigned char *reused = (unsigned char *)fiber_arena_alloc(0, 100);
    if (reused == 0 || (uintptr_t)reused != first_address) {
        return fail("arena_reuse");
    }
    if (first->allocations != 2 || fiber_arena_peak(first) != 100) {
        return fail("arena_reuse_accounting");
    }

    serial_puts("RBOS_L2_ARENA_OK\n");
    serial_puts("RBOS_L2_ARENA_REUSE_OK\n");
    return 0;
}

int mem_selftest(void)
{
    if (test_memmap() != 0) {
        return -1;
    }
    if (test_frames() != 0) {
        return -1;
    }
    if (test_page_mapping() != 0) {
        return -1;
    }
    if (test_heap() != 0) {
        return -1;
    }
    if (test_arenas() != 0) {
        return -1;
    }

    return 0;
}
