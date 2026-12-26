#include "pmm.h"
#include "memmap.h"
#include "memutil.h"

#define PMM_MAX_FRAMES ((uint64_t)(PMM_MAX_PHYSICAL / PMM_PAGE_SIZE))
#define PMM_BITMAP_WORDS ((uint64_t)(PMM_MAX_FRAMES / 64ULL))

extern char _kernel_start[];
extern char _kernel_end[];

static uint64_t frame_bitmap[PMM_BITMAP_WORDS];
static uint64_t managed_frames;
static uint64_t free_frames;
static uint64_t next_hint;
static struct pmm_stats stats;

static uint64_t align_up_u64(uint64_t value, uint64_t alignment)
{
    uint64_t remainder = value % alignment;

    if (remainder == 0) {
        return value;
    }

    return value + alignment - remainder;
}

static void bit_set(uint64_t frame)
{
    frame_bitmap[frame / 64ULL] |= (1ULL << (frame % 64ULL));
}

static void bit_clear(uint64_t frame)
{
    frame_bitmap[frame / 64ULL] &= ~(1ULL << (frame % 64ULL));
}

static int bit_test(uint64_t frame)
{
    return (int)((frame_bitmap[frame / 64ULL] >> (frame % 64ULL)) & 1ULL);
}

static void refresh_stats(void)
{
    stats.total_frames = managed_frames;
    stats.free_frames = free_frames;
    stats.used_frames = managed_frames - free_frames;
    stats.managed_bytes = managed_frames * PMM_PAGE_SIZE;
    stats.available_regions = memmap_get()->available_count;
}

static void reserve_range(uint64_t base, uint64_t end)
{
    if (end <= base) {
        return;
    }

    uint64_t first = base / PMM_PAGE_SIZE;
    uint64_t last = (end + PMM_PAGE_SIZE - 1ULL) / PMM_PAGE_SIZE;

    if (first >= managed_frames) {
        return;
    }
    if (last > managed_frames) {
        last = managed_frames;
    }

    for (uint64_t frame = first; frame < last; ++frame) {
        bit_set(frame);
    }
}

int pmm_init(void)
{
    const struct memmap_info *map = memmap_get();

    if (map == 0 || map->available_count == 0) {
        return -1;
    }

    for (uint64_t word = 0; word < PMM_BITMAP_WORDS; ++word) {
        frame_bitmap[word] = ~0ULL;
    }

    uint64_t highest = map->highest_address;
    if (highest > PMM_MAX_PHYSICAL) {
        highest = PMM_MAX_PHYSICAL;
    }

    managed_frames = (highest + PMM_PAGE_SIZE - 1ULL) / PMM_PAGE_SIZE;
    if (managed_frames > PMM_MAX_FRAMES) {
        managed_frames = PMM_MAX_FRAMES;
    }

    for (uint32_t region = 0; region < map->available_count; ++region) {
        uint64_t base = align_up_u64(map->available[region].base, PMM_PAGE_SIZE);
        uint64_t end = map->available[region].end;

        if (end > PMM_MAX_PHYSICAL) {
            end = PMM_MAX_PHYSICAL;
        }
        if (end <= base) {
            continue;
        }

        uint64_t first = base / PMM_PAGE_SIZE;
        uint64_t last = end / PMM_PAGE_SIZE;

        if (first >= managed_frames) {
            continue;
        }
        if (last > managed_frames) {
            last = managed_frames;
        }

        for (uint64_t frame = first; frame < last; ++frame) {
            bit_clear(frame);
        }
    }

    reserve_range(0, 0x100000ULL);
    reserve_range((uint64_t)(uintptr_t)_kernel_start,
                  (uint64_t)(uintptr_t)_kernel_end);

    for (uint32_t region = 0; region < map->reserved_count; ++region) {
        reserve_range(map->reserved[region].base, map->reserved[region].end);
    }

    free_frames = 0;
    for (uint64_t frame = 0; frame < managed_frames; ++frame) {
        if (bit_test(frame) == 0) {
            free_frames++;
        }
    }

    next_hint = 0;
    refresh_stats();

    if (free_frames == 0) {
        return -1;
    }

    return 0;
}

uint64_t pmm_alloc_frame(void)
{
    if (free_frames == 0 || managed_frames == 0) {
        return 0;
    }

    for (uint64_t offset = 0; offset < managed_frames; ++offset) {
        uint64_t frame = (next_hint + offset) % managed_frames;

        if (bit_test(frame) == 0) {
            bit_set(frame);
            free_frames--;
            next_hint = (frame + 1ULL) % managed_frames;
            refresh_stats();
            return frame * PMM_PAGE_SIZE;
        }
    }

    return 0;
}

int pmm_alloc_contiguous(size_t count, uint64_t *out_phys)
{
    if (out_phys == 0 || count == 0) {
        return -1;
    }

    uint64_t wanted = (uint64_t)count;
    if (wanted > managed_frames) {
        return -1;
    }

    uint64_t limit = managed_frames - wanted;
    uint64_t start = 0;

    while (start <= limit) {
        uint64_t run = 0;

        while (run < wanted && bit_test(start + run) == 0) {
            run++;
        }

        if (run == wanted) {
            for (uint64_t index = 0; index < wanted; ++index) {
                bit_set(start + index);
            }
            free_frames -= wanted;
            next_hint = (start + wanted) % managed_frames;
            refresh_stats();
            *out_phys = start * PMM_PAGE_SIZE;
            return 0;
        }

        start += run + 1ULL;
    }

    return -1;
}

int pmm_free_frame(uint64_t phys)
{
    if (phys == 0 || (phys % PMM_PAGE_SIZE) != 0) {
        return -1;
    }

    uint64_t frame = phys / PMM_PAGE_SIZE;
    if (frame >= managed_frames) {
        return -1;
    }
    if (bit_test(frame) == 0) {
        return -1;
    }

    bit_clear(frame);
    free_frames++;
    if (frame < next_hint) {
        next_hint = frame;
    }
    refresh_stats();

    return 0;
}

int pmm_frame_is_used(uint64_t phys)
{
    if ((phys % PMM_PAGE_SIZE) != 0) {
        return 1;
    }

    uint64_t frame = phys / PMM_PAGE_SIZE;
    if (frame >= managed_frames) {
        return 1;
    }

    return bit_test(frame);
}

uint64_t pmm_total_frames(void)
{
    return managed_frames;
}

uint64_t pmm_free_frames(void)
{
    return free_frames;
}

uint64_t pmm_used_frames(void)
{
    return managed_frames - free_frames;
}

const struct pmm_stats *pmm_get_stats(void)
{
    return &stats;
}
