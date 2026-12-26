#include "mmap.h"

#include "gdt.h"
#include "memutil.h"
#include "pmm.h"
#include "serial.h"
#include "vmm.h"

#define MMAP_PAGE_UNMAPPED 0u
#define MMAP_PAGE_PRESENT 1u
#define MMAP_PAGE_SWAPPED 2u
#define MMAP_PAGE_RETIRED 3u

#define MMAP_SWAP_INVALID 0xFFFFFFFFu
#define MMAP_COW_SLOTS (MMAP_MAX_SPACES * MMAP_MAX_AREAS * MMAP_MAX_PAGES)
#define MMAP_MPROTECT_MAX_PAGES (MMAP_MAX_AREAS * MMAP_MAX_PAGES)
#define MMAP_VIRTUAL_BASE 0x000000C000000000ULL
#define MMAP_VIRTUAL_LIMIT 0x0000010000000000ULL

#define MMAP_FAULT_PRESENT (1ULL << 0)
#define MMAP_FAULT_WRITE (1ULL << 1)
#define MMAP_FAULT_USER (1ULL << 2)
#define MMAP_FAULT_RESERVED (1ULL << 3)
#define MMAP_FAULT_INSTRUCTION (1ULL << 4)
#define MMAP_FAULT_VALID_MASK                                                    \
    (MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE | MMAP_FAULT_USER |                   \
     MMAP_FAULT_RESERVED | MMAP_FAULT_INSTRUCTION)

#define MMAP_ERR_OOM (-2)

#define MMAP_INJECT_DISABLED 0xFFFFFFFFu
#define MMAP_RFLAGS_IF (1ULL << 9)

struct swap_slot {
    int used;
    uint64_t sequence;
    uint8_t data[MMAP_PAGE_SIZE];
};

struct cow_entry {
    int used;
    uint64_t phys;
    uint32_t refs;
};

static struct mmap_space spaces[MMAP_MAX_SPACES];
static struct swap_slot swap_slots[MMAP_SWAP_SLOTS];
static struct cow_entry cow_table[MMAP_COW_SLOTS];
static struct mmap_stats stats;
static struct mmap_space *current_space;
static uint64_t next_virtual = MMAP_VIRTUAL_BASE;
static uint64_t next_swap_sequence;
static uint32_t next_space_id = 1;
static int mmap_ready;
static volatile int mmap_lock_word;
static volatile uint32_t inject_frame_at = MMAP_INJECT_DISABLED;
static volatile uint32_t inject_map_at = MMAP_INJECT_DISABLED;
static volatile uint32_t inject_protect_at = MMAP_INJECT_DISABLED;

/* Rollback journal for mmap_mprotect(); protected by the global mmap lock. */
static uint64_t mprotect_saved_virt[MMAP_MPROTECT_MAX_PAGES];
static uint32_t mprotect_saved_prot[MMAP_MPROTECT_MAX_PAGES];
static uint8_t mprotect_saved_writable[MMAP_MPROTECT_MAX_PAGES];

static uint64_t align_up_page(uint64_t value)
{
    return (value + MMAP_PAGE_SIZE - 1ULL) & ~(MMAP_PAGE_SIZE - 1ULL);
}

static uint64_t mmap_lock_acquire(void)
{
    uint64_t flags;

    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) : : "memory");
    while (__atomic_exchange_n(&mmap_lock_word, 1, __ATOMIC_ACQUIRE) != 0) {
        __asm__ volatile("pause" : : : "memory");
    }

    return flags;
}

static void mmap_lock_release(uint64_t flags)
{
    __atomic_store_n(&mmap_lock_word, 0, __ATOMIC_RELEASE);
    if ((flags & MMAP_RFLAGS_IF) != 0) {
        __asm__ volatile("sti" : : : "memory");
    }
}

static int inject_should_fail(volatile uint32_t *counter)
{
    if (*counter == MMAP_INJECT_DISABLED) {
        return 0;
    }
    if (*counter == 0) {
        *counter = MMAP_INJECT_DISABLED;
        return 1;
    }

    (*counter)--;
    return 0;
}

static void inject_reset(void)
{
    inject_frame_at = MMAP_INJECT_DISABLED;
    inject_map_at = MMAP_INJECT_DISABLED;
    inject_protect_at = MMAP_INJECT_DISABLED;
}

static int mmap_fail(const char *stage)
{
    serial_puts("RBOS_L2_MMAP_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    return -1;
}

static struct swap_slot *swap_slot_lookup(uint32_t index)
{
    if (index >= MMAP_SWAP_SLOTS) {
        return 0;
    }

    return &swap_slots[index];
}

static int swap_slot_alloc(uint32_t *slot_out)
{
    if (slot_out == 0) {
        return -1;
    }

    for (uint32_t index = 0; index < MMAP_SWAP_SLOTS; ++index) {
        if (swap_slots[index].used == 0) {
            swap_slots[index].used = 1;
            swap_slots[index].sequence = ++next_swap_sequence;
            memset(swap_slots[index].data, 0, MMAP_PAGE_SIZE);
            *slot_out = index;
            return 0;
        }
    }

    return -1;
}

static void swap_slot_free(uint32_t index)
{
    if (index < MMAP_SWAP_SLOTS) {
        swap_slots[index].used = 0;
    }
}

static uint32_t swap_slots_used(void)
{
    uint32_t count = 0;

    for (uint32_t index = 0; index < MMAP_SWAP_SLOTS; ++index) {
        if (swap_slots[index].used != 0) {
            count++;
        }
    }

    return count;
}

static struct cow_entry *cow_lookup(uint64_t phys)
{
    for (uint32_t index = 0; index < MMAP_COW_SLOTS; ++index) {
        if (cow_table[index].used != 0 && cow_table[index].phys == phys) {
            return &cow_table[index];
        }
    }

    return 0;
}

static uint32_t cow_refs(uint64_t phys)
{
    struct cow_entry *entry = cow_lookup(phys);

    return entry == 0 ? 0u : entry->refs;
}

static int cow_acquire(uint64_t phys)
{
    struct cow_entry *entry = cow_lookup(phys);

    if (entry != 0) {
        entry->refs++;
        return 0;
    }

    for (uint32_t index = 0; index < MMAP_COW_SLOTS; ++index) {
        if (cow_table[index].used == 0) {
            cow_table[index].used = 1;
            cow_table[index].phys = phys;
            cow_table[index].refs = 1;
            return 0;
        }
    }

    return -1;
}

static int cow_release(uint64_t phys)
{
    struct cow_entry *entry = cow_lookup(phys);

    if (entry == 0) {
        return pmm_free_frame(phys);
    }

    if (entry->refs > 1) {
        entry->refs--;
        return 0;
    }

    entry->used = 0;
    entry->refs = 0;
    entry->phys = 0;

    return pmm_free_frame(phys);
}

static int swap_out_page_locked(struct mmap_area *area, uint32_t index,
                                uint32_t *slot_out)
{
    struct mmap_page *page = &area->pages[index];
    struct swap_slot *slot;
    uint32_t slot_index = 0;
    uint64_t virt;

    if (page->state != MMAP_PAGE_PRESENT) {
        return -1;
    }
    if (swap_slot_alloc(&slot_index) != 0) {
        return -1;
    }

    slot = swap_slot_lookup(slot_index);
    if (slot == 0) {
        swap_slot_free(slot_index);
        return -1;
    }

    memcpy(slot->data, (void *)(uintptr_t)page->phys, MMAP_PAGE_SIZE);

    virt = area->base + (uint64_t)index * MMAP_PAGE_SIZE;
    (void)vmm_unmap_page(virt);
    (void)cow_release(page->phys);

    page->state = MMAP_PAGE_SWAPPED;
    page->phys = 0;
    page->writable = 0;
    page->swap_slot = slot_index;
    stats.reclaims++;

    if (slot_out != 0) {
        *slot_out = slot_index;
    }

    return 0;
}

static int reclaim_victim_locked(struct mmap_space *space,
                                 struct mmap_area *exclude_area,
                                 uint32_t exclude_index)
{
    if (space == 0 || space->used == 0) {
        return -1;
    }

    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *area = &space->areas[area_index];

        if (area->used == 0) {
            continue;
        }

        for (uint32_t page_index = 0; page_index < area->page_count;
             ++page_index) {
            struct mmap_page *page = &area->pages[page_index];

            if (area == exclude_area && page_index == exclude_index) {
                continue;
            }
            if (page->state != MMAP_PAGE_PRESENT ||
                cow_refs(page->phys) != 1U) {
                continue;
            }

            if (swap_out_page_locked(area, page_index, 0) == 0) {
                return 0;
            }
        }
    }

    return -1;
}

static int area_all_retired(const struct mmap_area *area)
{
    for (uint32_t index = 0; index < area->page_count; ++index) {
        if (area->pages[index].state != MMAP_PAGE_RETIRED) {
            return 0;
        }
    }

    return 1;
}

static int space_has_areas(const struct mmap_space *space)
{
    for (uint32_t index = 0; index < MMAP_MAX_AREAS; ++index) {
        if (space->areas[index].used != 0) {
            return 1;
        }
    }

    return 0;
}

static int resolve_in_space(struct mmap_space *space, uint64_t addr,
                            struct mmap_area **area_out, uint32_t *page_out)
{
    if (space == 0 || space->used == 0) {
        return 0;
    }

    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS;
         ++area_index) {
        struct mmap_area *area = &space->areas[area_index];
        uint64_t end;

        if (area->used == 0 || area->page_count == 0) {
            continue;
        }

        end = area->base + (uint64_t)area->page_count * MMAP_PAGE_SIZE;
        if (addr < area->base || addr >= end) {
            continue;
        }

        if (area_out != 0) {
            *area_out = area;
        }
        if (page_out != 0) {
            *page_out = (uint32_t)((addr - area->base) / MMAP_PAGE_SIZE);
        }
        return 1;
    }

    return 0;
}

static int release_page(struct mmap_area *area, uint32_t index, uint64_t virt)
{
    struct mmap_page *page = &area->pages[index];

    if (page->state == MMAP_PAGE_PRESENT) {
        (void)vmm_unmap_page(virt);
        (void)cow_release(page->phys);
    } else if (page->state == MMAP_PAGE_SWAPPED) {
        swap_slot_free(page->swap_slot);
    }

    page->state = MMAP_PAGE_UNMAPPED;
    page->writable = 0;
    page->phys = 0;
    page->swap_slot = MMAP_SWAP_INVALID;
    return 0;
}

static void retire_page(struct mmap_area *area, uint32_t index, uint64_t virt)
{
    (void)release_page(area, index, virt);
    area->pages[index].state = MMAP_PAGE_RETIRED;
}

static void release_space_areas_locked(struct mmap_space *space)
{
    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *area = &space->areas[area_index];

        if (area->used == 0) {
            continue;
        }

        for (uint32_t page_index = 0; page_index < area->page_count;
             ++page_index) {
            uint64_t virt = area->base +
                            (uint64_t)page_index * MMAP_PAGE_SIZE;

            (void)release_page(area, page_index, virt);
        }

        area->used = 0;
        if (stats.areas > 0) {
            stats.areas--;
        }
    }

    space->next_base = 0;
}

static uint64_t page_protection(uint32_t prot)
{
    uint64_t flags = VMM_FLAG_USER;

    if ((prot & MMAP_PROT_WRITE) != 0) {
        flags |= VMM_FLAG_WRITABLE;
    }
    if ((prot & MMAP_PROT_EXEC) == 0 && vmm_nx_supported() != 0) {
        flags |= VMM_FLAG_NX;
    }

    return flags;
}

static uint64_t cow_shared_protection(uint32_t prot)
{
    return page_protection(prot) & ~VMM_FLAG_WRITABLE;
}

static int map_demand_page(struct mmap_space *space, struct mmap_area *area,
                           uint32_t index, uint64_t virt)
{
    struct mmap_page *page = &area->pages[index];
    uint64_t phys;
    uint64_t flags = page_protection(page->prot);

    if (inject_should_fail(&inject_frame_at)) {
        return -1;
    }

    phys = pmm_alloc_frame();
    if (phys == 0 && reclaim_victim_locked(space, area, index) == 0) {
        phys = pmm_alloc_frame();
    }
    if (phys == 0) {
        return MMAP_ERR_OOM;
    }

    memset((void *)(uintptr_t)phys, 0, MMAP_PAGE_SIZE);

    if (inject_should_fail(&inject_map_at)) {
        (void)pmm_free_frame(phys);
        return -1;
    }
    if (vmm_map_page(virt, phys, flags) != 0) {
        (void)pmm_free_frame(phys);
        return -1;
    }
    if (cow_acquire(phys) != 0) {
        (void)vmm_unmap_page(virt);
        (void)pmm_free_frame(phys);
        return -1;
    }

    page->state = MMAP_PAGE_PRESENT;
    page->phys = phys;
    page->swap_slot = MMAP_SWAP_INVALID;
    page->writable = (uint8_t)((page->prot & MMAP_PROT_WRITE) != 0);
    stats.demand_faults++;
    return 0;
}

static int swap_in_page(struct mmap_space *space, struct mmap_area *area,
                        uint32_t index, uint64_t virt)
{
    struct mmap_page *page = &area->pages[index];
    struct swap_slot *slot = swap_slot_lookup(page->swap_slot);
    uint64_t phys;
    uint64_t flags = page_protection(page->prot);

    if (slot == 0 || slot->used == 0) {
        return -1;
    }

    if (inject_should_fail(&inject_frame_at)) {
        return -1;
    }

    phys = pmm_alloc_frame();
    if (phys == 0 && reclaim_victim_locked(space, area, index) == 0) {
        phys = pmm_alloc_frame();
    }
    if (phys == 0) {
        return MMAP_ERR_OOM;
    }

    memcpy((void *)(uintptr_t)phys, slot->data, MMAP_PAGE_SIZE);

    if (inject_should_fail(&inject_map_at)) {
        (void)pmm_free_frame(phys);
        return -1;
    }
    if (vmm_map_page(virt, phys, flags) != 0) {
        (void)pmm_free_frame(phys);
        return -1;
    }
    if (cow_acquire(phys) != 0) {
        (void)vmm_unmap_page(virt);
        (void)pmm_free_frame(phys);
        return -1;
    }

    swap_slot_free(page->swap_slot);
    page->state = MMAP_PAGE_PRESENT;
    page->phys = phys;
    page->swap_slot = MMAP_SWAP_INVALID;
    page->writable = (uint8_t)((page->prot & MMAP_PROT_WRITE) != 0);
    stats.swapins++;
    return 0;
}

static int cow_fault_page(struct mmap_space *space, struct mmap_area *area,
                          uint32_t index, uint64_t virt)
{
    struct mmap_page *page = &area->pages[index];
    uint64_t old_phys = page->phys;
    uint64_t flags = page_protection(page->prot);

    if (cow_refs(old_phys) > 1) {
        uint64_t new_phys;

        if (inject_should_fail(&inject_frame_at)) {
            return -1;
        }

        new_phys = pmm_alloc_frame();
        if (new_phys == 0 &&
            reclaim_victim_locked(space, area, index) == 0) {
            new_phys = pmm_alloc_frame();
        }
        if (new_phys == 0) {
            return MMAP_ERR_OOM;
        }

        memcpy((void *)(uintptr_t)new_phys, (void *)(uintptr_t)old_phys,
               MMAP_PAGE_SIZE);

        if (cow_acquire(new_phys) != 0) {
            (void)pmm_free_frame(new_phys);
            return -1;
        }
        if (vmm_remap_page(virt, new_phys, flags) != 0) {
            (void)cow_release(new_phys);
            return -1;
        }

        (void)cow_release(old_phys);
        page->phys = new_phys;
    } else {
        if (vmm_protect_page(virt, flags) != 0) {
            return -1;
        }
    }

    page->writable = 1;
    stats.cow_faults++;
    return 0;
}

int mmap_init(void)
{
    memset(spaces, 0, sizeof(spaces));
    memset(swap_slots, 0, sizeof(swap_slots));
    memset(cow_table, 0, sizeof(cow_table));
    memset(&stats, 0, sizeof(stats));

    current_space = 0;
    mmap_lock_word = 0;
    inject_reset();
    next_virtual = MMAP_VIRTUAL_BASE;
    next_swap_sequence = 0;
    next_space_id = 1;
    mmap_ready = 1;

    return 0;
}

struct mmap_space *mmap_space_create(void)
{
    struct mmap_space *result = 0;
    uint64_t lock_flags = mmap_lock_acquire();

    if (mmap_ready == 0) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    for (uint32_t index = 0; index < MMAP_MAX_SPACES; ++index) {
        if (spaces[index].used == 0) {
            memset(&spaces[index], 0, sizeof(spaces[index]));
            spaces[index].used = 1;
            spaces[index].id = next_space_id++;
            spaces[index].next_base = 0;
            stats.spaces++;
            result = &spaces[index];
            break;
        }
    }

    mmap_lock_release(lock_flags);
    return result;
}

int mmap_space_destroy(struct mmap_space *space)
{
    uint64_t lock_flags = mmap_lock_acquire();

    if (space == 0 || space->used == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    release_space_areas_locked(space);
    if (current_space == space) {
        current_space = 0;
    }

    memset(space, 0, sizeof(*space));
    stats.spaces--;
    mmap_lock_release(lock_flags);
    return 0;
}

static int virtual_range_overlaps(uint64_t base, uint64_t span)
{
    uint64_t end = base + span;

    for (uint32_t space_index = 0; space_index < MMAP_MAX_SPACES;
         ++space_index) {
        const struct mmap_space *space = &spaces[space_index];

        if (space->used == 0) {
            continue;
        }

        for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS;
             ++area_index) {
            const struct mmap_area *area = &space->areas[area_index];
            uint64_t area_end;

            if (area->used == 0 || area->page_count == 0) {
                continue;
            }

            area_end = area->base +
                       (uint64_t)area->page_count * MMAP_PAGE_SIZE;
            if (base < area_end && area->base < end) {
                return 1;
            }
        }
    }

    return 0;
}

static uint64_t virtual_range_advance(uint64_t base, uint64_t span)
{
    uint64_t end = base + span;
    uint64_t next = base;

    for (uint32_t space_index = 0; space_index < MMAP_MAX_SPACES;
         ++space_index) {
        const struct mmap_space *space = &spaces[space_index];

        if (space->used == 0) {
            continue;
        }

        for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS;
             ++area_index) {
            const struct mmap_area *area = &space->areas[area_index];
            uint64_t area_end;

            if (area->used == 0 || area->page_count == 0) {
                continue;
            }

            area_end = area->base +
                       (uint64_t)area->page_count * MMAP_PAGE_SIZE;
            if (base < area_end && area->base < end && area_end > next) {
                next = area_end;
            }
        }
    }

    return next;
}

static int alloc_virtual_span(uint64_t span, uint64_t *base_out)
{
    uint64_t base = MMAP_VIRTUAL_BASE;

    if (base_out == 0 || span == 0 ||
        span > MMAP_VIRTUAL_LIMIT - MMAP_VIRTUAL_BASE) {
        return -1;
    }

    while (base <= MMAP_VIRTUAL_LIMIT - span) {
        if (virtual_range_overlaps(base, span) == 0) {
            *base_out = base;
            return 0;
        }

        uint64_t next = virtual_range_advance(base, span);
        if (next <= base) {
            return -1;
        }
        base = align_up_page(next);
    }

    return -1;
}

static int reuse_retired_hole(struct mmap_space *space, uint64_t pages,
                              uint32_t flags, uint64_t *base_out)
{
    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *area = &space->areas[area_index];

        if (area->used == 0 || area->is_stack != 0 || area->flags != flags) {
            continue;
        }

        for (uint64_t start = 0; start + pages <= area->page_count; ++start) {
            uint64_t run = 0;

            while (run < pages &&
                   area->pages[start + run].state == MMAP_PAGE_RETIRED) {
                run++;
            }

            if (run != pages) {
                continue;
            }

            for (uint64_t index = 0; index < pages; ++index) {
                struct mmap_page *page = &area->pages[start + index];

                page->state = MMAP_PAGE_UNMAPPED;
                page->writable = 0;
                page->prot = flags & MMAP_PROT_MASK;
                page->phys = 0;
                page->swap_slot = MMAP_SWAP_INVALID;
            }

            *base_out = area->base + start * MMAP_PAGE_SIZE;
            return 1;
        }
    }

    return 0;
}

void *mmap_anon(struct mmap_space *space, size_t length, uint32_t flags)
{
    uint64_t pages;
    uint64_t span;
    uint64_t base = 0;
    struct mmap_area *area = 0;
    void *result = 0;
    uint64_t lock_flags;

    if (space == 0 || length == 0) {
        return 0;
    }

    lock_flags = mmap_lock_acquire();
    if (mmap_ready == 0 || space->used == 0) {
        mmap_lock_release(lock_flags);
        return 0;
    }
    if ((flags & MMAP_MAP_ANONYMOUS) == 0 ||
        (uint64_t)length > (uint64_t)MMAP_MAX_PAGES * MMAP_PAGE_SIZE) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    pages = ((uint64_t)length + MMAP_PAGE_SIZE - 1ULL) / MMAP_PAGE_SIZE;
    if (pages == 0 || pages > MMAP_MAX_PAGES) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    span = pages * MMAP_PAGE_SIZE;
    if (reuse_retired_hole(space, pages, flags, &base) != 0) {
        space->next_base = base + span;
        result = (void *)(uintptr_t)base;
        mmap_lock_release(lock_flags);
        return result;
    }

    for (uint32_t index = 0; index < MMAP_MAX_AREAS; ++index) {
        if (space->areas[index].used == 0) {
            area = &space->areas[index];
            break;
        }
    }

    if (area == 0) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    if (alloc_virtual_span(span, &base) != 0) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    memset(area, 0, sizeof(*area));
    area->used = 1;
    area->base = base;
    area->page_count = (uint32_t)pages;
    area->flags = flags;

    for (uint32_t index = 0; index < area->page_count; ++index) {
        area->pages[index].state = MMAP_PAGE_UNMAPPED;
        area->pages[index].prot = flags & MMAP_PROT_MASK;
        area->pages[index].swap_slot = MMAP_SWAP_INVALID;
    }

    next_virtual = base + span;
    space->next_base = next_virtual;
    stats.areas++;
    result = (void *)(uintptr_t)base;

    mmap_lock_release(lock_flags);
    return result;
}

void *mmap_stack(struct mmap_space *space, size_t max_size)
{
    uint64_t pages;
    uint64_t span;
    uint64_t base = 0;
    struct mmap_area *area = 0;
    void *result = 0;
    uint64_t lock_flags;
    uint32_t flags = MMAP_PROT_READ | MMAP_PROT_WRITE |
                     MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE;

    if (space == 0 || max_size == 0 ||
        (uint64_t)max_size > (uint64_t)MMAP_MAX_PAGES * MMAP_PAGE_SIZE) {
        return 0;
    }

    pages = ((uint64_t)max_size + MMAP_PAGE_SIZE - 1ULL) / MMAP_PAGE_SIZE;
    if (pages < (uint64_t)MMAP_STACK_GUARD_PAGES + 1ULL ||
        pages > MMAP_MAX_PAGES) {
        return 0;
    }
    span = pages * MMAP_PAGE_SIZE;

    lock_flags = mmap_lock_acquire();
    if (mmap_ready == 0 || space->used == 0) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    for (uint32_t index = 0; index < MMAP_MAX_AREAS; ++index) {
        if (space->areas[index].used == 0) {
            area = &space->areas[index];
            break;
        }
    }
    if (area == 0 || alloc_virtual_span(span, &base) != 0) {
        mmap_lock_release(lock_flags);
        return 0;
    }

    memset(area, 0, sizeof(*area));
    area->used = 1;
    area->is_stack = 1;
    area->base = base;
    area->page_count = (uint32_t)pages;
    area->flags = flags;

    for (uint32_t index = 0; index < area->page_count; ++index) {
        area->pages[index].state = MMAP_PAGE_UNMAPPED;
        area->pages[index].prot = flags & MMAP_PROT_MASK;
        area->pages[index].swap_slot = MMAP_SWAP_INVALID;
    }
    for (uint32_t index = 0; index < MMAP_STACK_GUARD_PAGES; ++index) {
        area->pages[index].prot = MMAP_PROT_NONE;
    }

    next_virtual = base + span;
    space->next_base = next_virtual;
    stats.areas++;
    result = (void *)(uintptr_t)(base + span);

    mmap_lock_release(lock_flags);
    return result;
}

struct mmap_space *mmap_current_space_get(void)
{
    return current_space;
}

void *mmap_area_base(const struct mmap_space *space, uint32_t index)
{
    if (space == 0 || space->used == 0 || index >= MMAP_MAX_AREAS) {
        return 0;
    }
    if (space->areas[index].used == 0) {
        return 0;
    }

    return (void *)(uintptr_t)space->areas[index].base;
}

static int apply_page_protection(struct mmap_page *page, uint64_t virt,
                                 uint32_t prot, uint8_t writable)
{
    uint64_t flags = writable != 0 ? page_protection(prot)
                                   : cow_shared_protection(prot);

    if (prot == MMAP_PROT_NONE) {
        if (page->state == MMAP_PAGE_PRESENT) {
            (void)vmm_unmap_page(virt);
        }
        page->writable = 0;
        return 0;
    }

    if (page->state == MMAP_PAGE_PRESENT) {
        uint64_t phys = 0;
        uint64_t existing = 0;
        int rc;

        if (vmm_query_page(virt, &phys, &existing) != 0) {
            rc = vmm_protect_page(virt, flags);
        } else {
            rc = vmm_map_page(virt, page->phys, flags);
        }
        if (rc != 0) {
            return -1;
        }
        page->writable = writable != 0 ? 1 : 0;
    } else {
        page->writable = 0;
    }

    return 0;
}

int mmap_mprotect(struct mmap_space *space, void *addr, size_t length,
                  uint32_t prot)
{
    uint64_t raw;
    uint64_t start;
    uint64_t end;
    uint64_t lock_flags;
    uint32_t new_prot = prot & MMAP_PROT_MASK;
    uint32_t saved_count = 0;

    if (space == 0 || addr == 0 || length == 0 ||
        (prot & ~MMAP_PROT_MASK) != 0) {
        return -1;
    }

    raw = (uint64_t)(uintptr_t)addr;
    if (raw < MMAP_VIRTUAL_BASE || raw > MMAP_VIRTUAL_LIMIT ||
        (uint64_t)length > MMAP_VIRTUAL_LIMIT - raw) {
        return -1;
    }

    start = raw & ~(MMAP_PAGE_SIZE - 1ULL);
    end = align_up_page(raw + (uint64_t)length);
    if (end <= start) {
        return -1;
    }

    lock_flags = mmap_lock_acquire();
    if (space->used == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    for (uint64_t virt = start; virt < end; virt += MMAP_PAGE_SIZE) {
        struct mmap_area *area = 0;
        uint32_t page_index = 0;

        if (resolve_in_space(space, virt, &area, &page_index) == 0 ||
            area->pages[page_index].state == MMAP_PAGE_RETIRED) {
            mmap_lock_release(lock_flags);
            return -1;
        }
    }

    for (uint64_t virt = start; virt < end; virt += MMAP_PAGE_SIZE) {
        struct mmap_area *area = 0;
        struct mmap_page *page;
        uint32_t page_index = 0;
        uint32_t old_prot;
        uint8_t old_writable;
        uint8_t writable = 0;

        (void)resolve_in_space(space, virt, &area, &page_index);
        page = &area->pages[page_index];
        old_prot = page->prot;
        old_writable = page->writable;

        /*
         * Granting write access to a COW-shared frame must not bypass fork
         * isolation.  Keep the PTE read-only and let the next write take a
         * genuine copy-on-write fault.
         */
        if ((new_prot & MMAP_PROT_WRITE) != 0 &&
            (page->state != MMAP_PAGE_PRESENT ||
             cow_refs(page->phys) <= 1U)) {
            writable = 1;
        }

        page->prot = new_prot;
        if (apply_page_protection(page, virt, new_prot, writable) != 0) {
            page->prot = old_prot;
            page->writable = old_writable;

            for (uint32_t index = 0; index < saved_count; ++index) {
                struct mmap_area *saved_area = 0;
                uint32_t saved_index = 0;

                if (resolve_in_space(space, mprotect_saved_virt[index],
                                     &saved_area, &saved_index) == 0) {
                    continue;
                }
                saved_area->pages[saved_index].prot =
                    mprotect_saved_prot[index];
                (void)apply_page_protection(
                    &saved_area->pages[saved_index],
                    mprotect_saved_virt[index], mprotect_saved_prot[index],
                    mprotect_saved_writable[index]);
            }

            mmap_lock_release(lock_flags);
            return -1;
        }

        if (saved_count < MMAP_MPROTECT_MAX_PAGES) {
            mprotect_saved_virt[saved_count] = virt;
            mprotect_saved_prot[saved_count] = old_prot;
            mprotect_saved_writable[saved_count] = old_writable;
        }
        saved_count++;
    }

    stats.mprotects++;
    mmap_lock_release(lock_flags);
    return 0;
}

int mmap_user_range_lock(struct mmap_space *space, void *addr, size_t length,
                         int write, int fault_in, uint64_t *lock_out)
{
    uint64_t raw;
    uint64_t start;
    uint64_t end;
    uint64_t lock_flags;
    uint32_t required = write != 0 ? MMAP_PROT_WRITE : MMAP_PROT_READ;

    if (lock_out == 0) {
        return -1;
    }
    if (space == 0) {
        space = current_space;
    }
    if (space == 0 || addr == 0 || length == 0) {
        return -1;
    }

    raw = (uint64_t)(uintptr_t)addr;
    if (raw < MMAP_VIRTUAL_BASE || raw > MMAP_VIRTUAL_LIMIT ||
        (uint64_t)length > MMAP_VIRTUAL_LIMIT - raw) {
        return -1;
    }

    start = raw & ~(MMAP_PAGE_SIZE - 1ULL);
    end = align_up_page(raw + (uint64_t)length);
    if (end <= start) {
        return -1;
    }

    lock_flags = mmap_lock_acquire();
    if (space->used == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    for (uint64_t virt = start; virt < end; virt += MMAP_PAGE_SIZE) {
        struct mmap_area *area = 0;
        struct mmap_page *page;
        uint32_t page_index = 0;
        uint32_t prot;

        if (resolve_in_space(space, virt, &area, &page_index) == 0) {
            mmap_lock_release(lock_flags);
            return -1;
        }

        page = &area->pages[page_index];
        prot = page->prot;
        if ((prot & required) == 0) {
            mmap_lock_release(lock_flags);
            return -1;
        }

        if (page->state == MMAP_PAGE_UNMAPPED) {
            if (fault_in == 0 ||
                map_demand_page(space, area, page_index, virt) != 0) {
                mmap_lock_release(lock_flags);
                return -1;
            }
            if (area->is_stack != 0) {
                stats.stack_grows++;
            }
        } else if (page->state == MMAP_PAGE_SWAPPED) {
            if (fault_in == 0 ||
                swap_in_page(space, area, page_index, virt) != 0) {
                mmap_lock_release(lock_flags);
                return -1;
            }
        } else if (page->state == MMAP_PAGE_PRESENT) {
            uint64_t phys = 0;
            uint64_t flags = 0;

            if (write != 0 && (prot & MMAP_PROT_WRITE) != 0 &&
                page->writable == 0 &&
                cow_fault_page(space, area, page_index, virt) != 0) {
                mmap_lock_release(lock_flags);
                return -1;
            }
            if (vmm_query_page(virt, &phys, &flags) == 0) {
                mmap_lock_release(lock_flags);
                return -1;
            }
        } else {
            mmap_lock_release(lock_flags);
            return -1;
        }
    }

    *lock_out = lock_flags;
    return 0;
}

void mmap_user_range_unlock(uint64_t lock_flags)
{
    mmap_lock_release(lock_flags);
}

int mmap_user_range(struct mmap_space *space, void *addr, size_t length,
                    int write, int fault_in)
{
    uint64_t lock_flags;

    if (mmap_user_range_lock(space, addr, length, write, fault_in,
                             &lock_flags) != 0) {
        return -1;
    }

    mmap_user_range_unlock(lock_flags);
    return 0;
}

int mmap_user_address(const void *addr)
{
    uint64_t raw = (uint64_t)(uintptr_t)addr;

    return raw >= MMAP_VIRTUAL_BASE && raw < MMAP_VIRTUAL_LIMIT;
}

int mmap_user_executable_in_space(struct mmap_space *space, const void *addr)
{
    uint64_t raw = (uint64_t)(uintptr_t)addr;
    uint64_t lock_flags;
    struct mmap_area *area = 0;
    uint32_t page_index = 0;
    uint32_t prot;
    int result = 0;

    if (raw < MMAP_VIRTUAL_BASE || raw >= MMAP_VIRTUAL_LIMIT) {
        return 0;
    }

    lock_flags = mmap_lock_acquire();
    if (space != 0 && space->used != 0 &&
        resolve_in_space(space, raw, &area, &page_index) != 0) {
        struct mmap_page *page = &area->pages[page_index];

        if (page->state != MMAP_PAGE_RETIRED) {
            prot = page->prot;
            result = (prot & MMAP_PROT_EXEC) != 0 ? 1 : 0;
        }
    }
    mmap_lock_release(lock_flags);

    return result;
}

int mmap_user_executable(const void *addr)
{
    return mmap_user_executable_in_space(current_space, addr);
}

int mmap_unmap(struct mmap_space *space, void *addr, size_t length)
{
    uint64_t raw;
    uint64_t start;
    uint64_t end;
    uint64_t lock_flags;

    if (space == 0 || addr == 0 || length == 0) {
        return -1;
    }

    raw = (uint64_t)(uintptr_t)addr;
    if (raw < MMAP_VIRTUAL_BASE || raw > MMAP_VIRTUAL_LIMIT ||
        (uint64_t)length > MMAP_VIRTUAL_LIMIT - raw) {
        return -1;
    }

    start = raw & ~(MMAP_PAGE_SIZE - 1ULL);
    end = align_up_page(raw + (uint64_t)length);
    if (end <= start) {
        return -1;
    }

    lock_flags = mmap_lock_acquire();
    if (space->used == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    for (uint64_t virt = start; virt < end; virt += MMAP_PAGE_SIZE) {
        struct mmap_area *area = 0;
        uint32_t page_index = 0;

        if (resolve_in_space(space, virt, &area, &page_index) == 0) {
            mmap_lock_release(lock_flags);
            return -1;
        }
    }

    for (uint64_t virt = start; virt < end; virt += MMAP_PAGE_SIZE) {
        struct mmap_area *area = 0;
        uint32_t page_index = 0;

        (void)resolve_in_space(space, virt, &area, &page_index);
        retire_page(area, page_index, virt);
    }

    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *area = &space->areas[area_index];

        if (area->used != 0 && area_all_retired(area)) {
            area->used = 0;
            if (stats.areas > 0) {
                stats.areas--;
            }
        }
    }

    mmap_lock_release(lock_flags);
    return 0;
}

static uint64_t space_present_pages(const struct mmap_space *space)
{
    uint64_t count = 0;

    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        const struct mmap_area *area = &space->areas[area_index];

        if (area->used == 0) {
            continue;
        }

        for (uint32_t page_index = 0; page_index < area->page_count;
             ++page_index) {
            const struct mmap_page *page = &area->pages[page_index];

            if (page->state == MMAP_PAGE_PRESENT) {
                count++;
            }
        }
    }

    return count;
}

static void restore_writable_pages(struct mmap_space *space)
{
    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *area = &space->areas[area_index];

        if (area->used == 0) {
            continue;
        }

        for (uint32_t page_index = 0; page_index < area->page_count;
             ++page_index) {
            struct mmap_page *page = &area->pages[page_index];
            uint64_t virt;

            if ((page->prot & MMAP_PROT_WRITE) == 0 ||
                page->state != MMAP_PAGE_PRESENT || page->writable != 0 ||
                cow_refs(page->phys) != 1) {
                continue;
            }

            virt = area->base + (uint64_t)page_index * MMAP_PAGE_SIZE;
            if (vmm_protect_page(virt, page_protection(page->prot)) == 0) {
                page->writable = 1;
            }
        }
    }
}

int mmap_fork(struct mmap_space *parent, struct mmap_space *child)
{
    uint64_t lock_flags;
    uint64_t shared_count = 0;
    int result = -1;

    if (parent == 0 || child == 0) {
        return -1;
    }

    lock_flags = mmap_lock_acquire();
    if (parent->used == 0 || child->used == 0 || parent == child ||
        space_has_areas(child) != 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *source = &parent->areas[area_index];
        struct mmap_area *target;
        uint64_t span;
        uint64_t base = 0;

        if (source->used == 0) {
            continue;
        }

        target = &child->areas[area_index];
        if (target->used != 0) {
            goto fork_fail;
        }

        span = (uint64_t)source->page_count * MMAP_PAGE_SIZE;
        if (alloc_virtual_span(span, &base) != 0) {
            goto fork_fail;
        }

        memset(target, 0, sizeof(*target));
        target->used = 1;
        target->base = base;
        target->page_count = source->page_count;
        target->flags = source->flags;
        target->is_stack = source->is_stack;
        stats.areas++;

        for (uint32_t page_index = 0; page_index < source->page_count;
             ++page_index) {
            struct mmap_page *source_page = &source->pages[page_index];
            struct mmap_page *target_page = &target->pages[page_index];
            uint64_t target_virt = base +
                                   (uint64_t)page_index * MMAP_PAGE_SIZE;

            target_page->swap_slot = MMAP_SWAP_INVALID;
            target_page->prot = source_page->prot;

            if (source_page->state == MMAP_PAGE_UNMAPPED) {
                target_page->state = MMAP_PAGE_UNMAPPED;
                continue;
            }

            if (source_page->state == MMAP_PAGE_RETIRED) {
                target_page->state = MMAP_PAGE_RETIRED;
                continue;
            }

            if (source_page->state == MMAP_PAGE_SWAPPED) {
                uint32_t slot = 0;
                struct swap_slot *source_slot =
                    swap_slot_lookup(source_page->swap_slot);

                if (source_slot == 0 || source_slot->used == 0 ||
                    swap_slot_alloc(&slot) != 0) {
                    goto fork_fail;
                }

                memcpy(swap_slots[slot].data, source_slot->data,
                       MMAP_PAGE_SIZE);
                target_page->state = MMAP_PAGE_SWAPPED;
                target_page->swap_slot = slot;
                continue;
            }

            if (source_page->prot == MMAP_PROT_NONE) {
                if (cow_acquire(source_page->phys) != 0) {
                    goto fork_fail;
                }
                target_page->state = MMAP_PAGE_PRESENT;
                target_page->phys = source_page->phys;
                target_page->writable = 0;
                stats.frames_shared++;
                continue;
            }

            if (inject_should_fail(&inject_map_at)) {
                goto fork_fail;
            }
            if (vmm_map_page(target_virt, source_page->phys,
                             cow_shared_protection(source_page->prot)) != 0) {
                goto fork_fail;
            }
            if (cow_acquire(source_page->phys) != 0) {
                (void)vmm_unmap_page(target_virt);
                goto fork_fail;
            }

            target_page->state = MMAP_PAGE_PRESENT;
            target_page->phys = source_page->phys;
            target_page->writable = 0;
            stats.frames_shared++;
        }
    }

    for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS; ++area_index) {
        struct mmap_area *source = &parent->areas[area_index];

        if (source->used == 0) {
            continue;
        }

        for (uint32_t page_index = 0; page_index < source->page_count;
             ++page_index) {
            struct mmap_page *source_page = &source->pages[page_index];
            uint64_t source_virt;

            if ((source_page->prot & MMAP_PROT_WRITE) == 0 ||
                source_page->state != MMAP_PAGE_PRESENT ||
                source_page->writable == 0) {
                continue;
            }

            if (inject_should_fail(&inject_protect_at)) {
                goto fork_fail;
            }

            source_virt = source->base +
                          (uint64_t)page_index * MMAP_PAGE_SIZE;
            if (vmm_protect_page(source_virt,
                                 cow_shared_protection(source_page->prot)) != 0) {
                goto fork_fail;
            }
            source_page->writable = 0;
        }
    }

    child->next_base = next_virtual;
    stats.forks++;
    result = 0;

fork_fail:
    if (result != 0) {
        shared_count = space_present_pages(child);
        release_space_areas_locked(child);
        if (stats.frames_shared >= shared_count) {
            stats.frames_shared -= shared_count;
        }
        restore_writable_pages(parent);
    }

    mmap_lock_release(lock_flags);
    return result;
}

int mmap_reclaim(struct mmap_space *space, void *addr, uint32_t *swap_slot_out)
{
    struct mmap_area *area = 0;
    uint32_t page_index = 0;
    uint32_t slot_index = 0;
    uint64_t raw;
    uint64_t lock_flags;
    int result = -1;

    if (space == 0 || addr == 0) {
        return -1;
    }

    raw = (uint64_t)(uintptr_t)addr;
    if ((raw % MMAP_PAGE_SIZE) != 0) {
        return -1;
    }

    lock_flags = mmap_lock_acquire();
    if (space->used == 0 ||
        resolve_in_space(space, raw, &area, &page_index) == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    if (swap_out_page_locked(area, page_index, &slot_index) == 0) {
        if (swap_slot_out != 0) {
            *swap_slot_out = slot_index;
        }
        result = 0;
    }

    mmap_lock_release(lock_flags);
    return result;
}

int mmap_set_current_space(struct mmap_space *space)
{
    uint64_t lock_flags = mmap_lock_acquire();

    if (space != 0 && space->used == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    current_space = space;
    mmap_lock_release(lock_flags);
    return 0;
}

int mmap_handle_page_fault(uint64_t addr, uint64_t error_code)
{
    struct mmap_space *space;
    struct mmap_area *area = 0;
    struct mmap_page *page;
    uint32_t page_index = 0;
    uint64_t virt;
    uint64_t lock_flags;
    int writable;
    int executable;
    int readable;
    int result = -1;

    if ((error_code & ~MMAP_FAULT_VALID_MASK) != 0 ||
        (error_code & MMAP_FAULT_RESERVED) != 0) {
        return -1;
    }

    lock_flags = mmap_lock_acquire();
    if (mmap_ready == 0 || current_space == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    space = current_space;
    if (resolve_in_space(space, addr, &area, &page_index) == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    page = &area->pages[page_index];
    readable = (page->prot & MMAP_PROT_READ) != 0;
    writable = (page->prot & MMAP_PROT_WRITE) != 0;
    executable = (page->prot & MMAP_PROT_EXEC) != 0;

    if ((error_code & MMAP_FAULT_INSTRUCTION) != 0) {
        if (executable == 0) {
            mmap_lock_release(lock_flags);
            return -1;
        }
    } else if ((error_code & MMAP_FAULT_WRITE) != 0) {
        if (writable == 0) {
            mmap_lock_release(lock_flags);
            return -1;
        }
    } else if (readable == 0) {
        mmap_lock_release(lock_flags);
        return -1;
    }

    virt = area->base + (uint64_t)page_index * MMAP_PAGE_SIZE;

    if ((error_code & MMAP_FAULT_PRESENT) == 0) {
        if (page->state == MMAP_PAGE_UNMAPPED) {
            result = map_demand_page(space, area, page_index, virt);
            if (result == 0 && area->is_stack != 0) {
                stats.stack_grows++;
            }
        } else if (page->state == MMAP_PAGE_SWAPPED) {
            result = swap_in_page(space, area, page_index, virt);
        }
    } else if (page->state == MMAP_PAGE_PRESENT &&
               (error_code & MMAP_FAULT_WRITE) != 0 &&
               page->writable == 0) {
        result = cow_fault_page(space, area, page_index, virt);
    }

    mmap_lock_release(lock_flags);
    return result;
}

const struct mmap_stats *mmap_get_stats(void)
{
    return &stats;
}

static int mmap_test_demand(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint64_t *window;
    uint64_t before;
    uint64_t phys = 0;
    uint64_t page_flags = 0;
    uint64_t word;

    if (space == 0) {
        return mmap_fail("demand_space");
    }

    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("demand_bind");
    }

    before = pmm_free_frames();
    window = (volatile uint64_t *)mmap_anon(space, 2 * MMAP_PAGE_SIZE,
                                            MMAP_PROT_READ |
                                                MMAP_PROT_WRITE |
                                                MMAP_MAP_ANONYMOUS |
                                                MMAP_MAP_PRIVATE);
    if (window == 0) {
        return mmap_fail("demand_map");
    }
    if ((((uintptr_t)window) % MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("demand_align");
    }
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) != 0) {
        return mmap_fail("demand_eager");
    }

    for (word = 0; word < (2 * MMAP_PAGE_SIZE) / sizeof(uint64_t); ++word) {
        if (window[word] != 0ULL) {
            return mmap_fail("demand_zero");
        }
    }
    if (vmm_translate((uint64_t)(uintptr_t)window + MMAP_PAGE_SIZE,
                      &phys) == 0) {
        return mmap_fail("demand_second_page");
    }
    if (before < pmm_free_frames() + 2ULL) {
        return mmap_fail("demand_frames");
    }

    window[0] = 0x1122334455667788ULL;
    window[MMAP_PAGE_SIZE / sizeof(uint64_t)] = 0x8877665544332211ULL;

    if (window[0] != 0x1122334455667788ULL ||
        window[MMAP_PAGE_SIZE / sizeof(uint64_t)] != 0x8877665544332211ULL) {
        return mmap_fail("demand_data");
    }
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) == 0) {
        return mmap_fail("demand_present");
    }
    if (vmm_query_page((uint64_t)(uintptr_t)window, &phys, &page_flags) == 0 ||
        (page_flags & VMM_FLAG_USER) == 0) {
        return mmap_fail("demand_user");
    }

    serial_puts("RBOS_L2_MMAP_USER_OK\n");
    serial_puts("RBOS_L2_MMAP_DEMAND_ZERO_OK PAGES=2\n");
    serial_puts("RBOS_L2_MMAP_DEMAND_OK PAGES=2\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("demand_destroy");
    }

    return 0;
}

static int mmap_test_cow(void)
{
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint64_t *parent_window;
    volatile uint64_t *child_window;
    uint64_t parent_phys = 0;
    uint64_t child_phys = 0;
    uint64_t split_phys = 0;
    uint64_t child_split_phys = 0;

    if (parent == 0 || child == 0) {
        return mmap_fail("cow_space");
    }

    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("cow_bind_parent");
    }

    parent_window = (volatile uint64_t *)mmap_anon(parent, MMAP_PAGE_SIZE,
                                                   MMAP_PROT_READ |
                                                       MMAP_PROT_WRITE |
                                                       MMAP_MAP_ANONYMOUS |
                                                       MMAP_MAP_PRIVATE);
    if (parent_window == 0) {
        return mmap_fail("cow_map");
    }

    parent_window[0] = 0xAAAAAAAAAAAAAAAAULL;
    if (vmm_translate((uint64_t)(uintptr_t)parent_window, &parent_phys) == 0) {
        return mmap_fail("cow_parent_map");
    }

    if (mmap_fork(parent, child) != 0) {
        return mmap_fail("cow_fork");
    }

    child_window = (volatile uint64_t *)mmap_area_base(child, 0);
    if (child_window == 0) {
        return mmap_fail("cow_child_base");
    }
    if (vmm_translate((uint64_t)(uintptr_t)child_window, &child_phys) == 0 ||
        child_phys != parent_phys) {
        return mmap_fail("cow_share");
    }
    if (child_window[0] != 0xAAAAAAAAAAAAAAAAULL) {
        return mmap_fail("cow_fork_data");
    }

    parent_window[0] = 0xBBBBBBBBBBBBBBBBULL;

    if (vmm_translate((uint64_t)(uintptr_t)parent_window, &split_phys) == 0 ||
        split_phys == parent_phys) {
        return mmap_fail("cow_parent_split");
    }
    if (vmm_translate((uint64_t)(uintptr_t)child_window, &child_phys) == 0 ||
        child_phys != parent_phys) {
        return mmap_fail("cow_child_share");
    }
    if (parent_window[0] != 0xBBBBBBBBBBBBBBBBULL ||
        child_window[0] != 0xAAAAAAAAAAAAAAAAULL) {
        return mmap_fail("cow_isolate");
    }

    if (mmap_set_current_space(child) != 0) {
        return mmap_fail("cow_bind_child");
    }

    child_window[0] = 0xCCCCCCCCCCCCCCCCULL;
    if (vmm_translate((uint64_t)(uintptr_t)child_window, &child_split_phys) ==
            0 ||
        child_split_phys == split_phys) {
        return mmap_fail("cow_child_split");
    }
    if (child_window[0] != 0xCCCCCCCCCCCCCCCCULL ||
        parent_window[0] != 0xBBBBBBBBBBBBBBBBULL) {
        return mmap_fail("cow_child_isolate");
    }

    serial_puts("RBOS_L2_MMAP_COW_OK PARENT=");
    serial_write_hex(split_phys);
    serial_puts(" CHILD=");
    serial_write_hex(child_split_phys);
    serial_puts("\n");

    if (mmap_space_destroy(child) != 0 || mmap_space_destroy(parent) != 0) {
        return mmap_fail("cow_destroy");
    }

    return 0;
}

static int mmap_test_swap(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint64_t *window;
    uint64_t phys = 0;
    uint64_t before;
    uint32_t slot = 0;

    if (space == 0) {
        return mmap_fail("swap_space");
    }

    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("swap_bind");
    }

    window = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                            MMAP_PROT_READ |
                                                MMAP_PROT_WRITE |
                                                MMAP_MAP_ANONYMOUS |
                                                MMAP_MAP_PRIVATE);
    if (window == 0) {
        return mmap_fail("swap_map");
    }

    window[0] = 0x5A5A5A5A5A5A5A5AULL;
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) == 0) {
        return mmap_fail("swap_map_present");
    }

    before = pmm_free_frames();
    if (mmap_reclaim(space, (void *)(uintptr_t)window, &slot) != 0) {
        return mmap_fail("swap_reclaim");
    }
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) != 0) {
        return mmap_fail("swap_still_present");
    }
    if (pmm_free_frames() != before + 1ULL) {
        return mmap_fail("swap_frame_release");
    }

    if (window[0] != 0x5A5A5A5A5A5A5A5AULL) {
        return mmap_fail("swap_data");
    }
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) == 0) {
        return mmap_fail("swap_reinstate");
    }
    if (pmm_free_frames() != before) {
        return mmap_fail("swap_frame_account");
    }

    serial_puts("RBOS_L2_MMAP_SWAP_OK SLOT=");
    serial_write_hex((uint64_t)slot);
    serial_puts("\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("swap_destroy");
    }

    return 0;
}

static int mmap_test_ring3(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint64_t *window;
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t index = MMAP_PAGE_SIZE / sizeof(uint64_t);

    if (space == 0) {
        return mmap_fail("ring3_space");
    }

    window = (volatile uint64_t *)mmap_anon(space, 2 * MMAP_PAGE_SIZE,
                                            MMAP_PROT_READ |
                                                MMAP_PROT_WRITE |
                                                MMAP_MAP_ANONYMOUS |
                                                MMAP_MAP_PRIVATE);
    if (window == 0) {
        return mmap_fail("ring3_map");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("ring3_bind");
    }
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) != 0) {
        return mmap_fail("ring3_eager");
    }
    if (gdt_ring3_demand_test((uint64_t)(uintptr_t)window) != 0) {
        return mmap_fail("ring3_fault");
    }
    if (window[0] != 0x5A5A5A5AULL || window[index] != 0x0A5A5A5AULL) {
        return mmap_fail("ring3_data");
    }
    if (vmm_query_page((uint64_t)(uintptr_t)window, &phys, &flags) == 0 ||
        (flags & (VMM_FLAG_USER | VMM_FLAG_WRITABLE)) !=
            (VMM_FLAG_USER | VMM_FLAG_WRITABLE)) {
        return mmap_fail("ring3_page0");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)window + MMAP_PAGE_SIZE, &phys,
                       &flags) == 0 ||
        (flags & (VMM_FLAG_USER | VMM_FLAG_WRITABLE)) !=
            (VMM_FLAG_USER | VMM_FLAG_WRITABLE)) {
        return mmap_fail("ring3_page1");
    }

    serial_puts("RBOS_L2_MMAP_USER_FAULT_OK PAGES=2\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("ring3_destroy");
    }

    return 0;
}

static int mmap_test_unmap(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *region;
    uint64_t phys = 0;
    uint64_t area_count;

    if (space == 0) {
        return mmap_fail("unmap_space");
    }

    region = (volatile uint8_t *)mmap_anon(space, 3 * MMAP_PAGE_SIZE,
                                           MMAP_PROT_READ |
                                               MMAP_PROT_WRITE |
                                               MMAP_MAP_ANONYMOUS |
                                               MMAP_MAP_PRIVATE);
    if (region == 0) {
        return mmap_fail("unmap_map");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("unmap_bind");
    }

    region[0] = 0x11;
    region[2 * MMAP_PAGE_SIZE] = 0x33;
    if (vmm_translate((uint64_t)(uintptr_t)region, &phys) == 0) {
        return mmap_fail("unmap_page0");
    }

    area_count = stats.areas;
    if (mmap_unmap(space, (void *)(uintptr_t)region, MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("unmap_partial");
    }
    if (vmm_translate((uint64_t)(uintptr_t)region, &phys) != 0) {
        return mmap_fail("unmap_partial_live");
    }
    if (region[2 * MMAP_PAGE_SIZE] != 0x33) {
        return mmap_fail("unmap_partial_data");
    }
    if (stats.areas != area_count) {
        return mmap_fail("unmap_partial_stats");
    }

    if (mmap_unmap(space,
                   (void *)(uintptr_t)(region + 2 * MMAP_PAGE_SIZE + 0x10),
                   MMAP_PAGE_SIZE - 0x20) != 0) {
        return mmap_fail("unmap_unaligned");
    }
    if (vmm_translate((uint64_t)(uintptr_t)(region + 2 * MMAP_PAGE_SIZE),
                      &phys) != 0) {
        return mmap_fail("unmap_unaligned_live");
    }

    if (mmap_unmap(space, (void *)(uintptr_t)region,
                   3 * MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("unmap_whole");
    }
    if (stats.areas + 1ULL != area_count) {
        return mmap_fail("unmap_whole_stats");
    }
    if (mmap_unmap(space, (void *)(uintptr_t)region,
                   3 * MMAP_PAGE_SIZE) == 0) {
        return mmap_fail("unmap_double");
    }

    region = (volatile uint8_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                           MMAP_PROT_READ |
                                               MMAP_PROT_WRITE |
                                               MMAP_MAP_ANONYMOUS |
                                               MMAP_MAP_PRIVATE);
    if (region == 0) {
        return mmap_fail("unmap_overrange_map");
    }
    region[0] = 0x44;
    area_count = stats.areas;
    if (mmap_unmap(space, (void *)(uintptr_t)region,
                   2 * MMAP_PAGE_SIZE) == 0) {
        return mmap_fail("unmap_overrange");
    }
    if (vmm_translate((uint64_t)(uintptr_t)region, &phys) == 0) {
        return mmap_fail("unmap_overrange_lost");
    }
    if (region[0] != 0x44) {
        return mmap_fail("unmap_overrange_data");
    }
    if (stats.areas != area_count) {
        return mmap_fail("unmap_overrange_stats");
    }

    if (mmap_unmap(space, (void *)(uintptr_t)region, MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("unmap_exact");
    }
    if (vmm_translate((uint64_t)(uintptr_t)region, &phys) != 0) {
        return mmap_fail("unmap_exact_live");
    }
    if (stats.areas + 1ULL != area_count) {
        return mmap_fail("unmap_exact_stats");
    }

    serial_puts("RBOS_L2_MMAP_UNMAP_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("unmap_destroy");
    }

    return 0;
}

static int mmap_test_edges(void)
{
    struct mmap_space *space = mmap_space_create();
    struct mmap_space *empty_parent = mmap_space_create();
    struct mmap_space *empty_child = mmap_space_create();
    void *large;
    void *small;
    void *child_page;
    uint64_t area_count;
    uint32_t slot = 0;

    if (space == 0 || empty_parent == 0 || empty_child == 0) {
        return mmap_fail("edge_space");
    }

    if (mmap_anon(0, MMAP_PAGE_SIZE,
                  MMAP_PROT_READ | MMAP_PROT_WRITE |
                      MMAP_MAP_ANONYMOUS) != 0) {
        return mmap_fail("edge_null_space");
    }
    if (mmap_anon(space, 0,
                  MMAP_PROT_READ | MMAP_PROT_WRITE |
                      MMAP_MAP_ANONYMOUS) != 0) {
        return mmap_fail("edge_zero_length");
    }
    if (mmap_anon(space, MMAP_PAGE_SIZE,
                  MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_PRIVATE) != 0) {
        return mmap_fail("edge_no_anon");
    }
    if (mmap_anon(space, (MMAP_MAX_PAGES + 1ULL) * MMAP_PAGE_SIZE,
                  MMAP_PROT_READ | MMAP_PROT_WRITE |
                      MMAP_MAP_ANONYMOUS) != 0) {
        return mmap_fail("edge_too_large");
    }

    if (mmap_fork(empty_parent, empty_child) != 0) {
        return mmap_fail("edge_empty_fork");
    }

    child_page = mmap_anon(empty_child, MMAP_PAGE_SIZE,
                           MMAP_PROT_READ | MMAP_PROT_WRITE |
                               MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (child_page == 0) {
        return mmap_fail("edge_child_map");
    }

    large = mmap_anon(space, MMAP_MAX_PAGES * MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE |
                          MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (large == 0) {
        return mmap_fail("edge_max_pages");
    }
    small = mmap_anon(space, 1,
                      MMAP_PROT_READ | MMAP_PROT_WRITE |
                          MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (small == 0) {
        return mmap_fail("edge_sub_page");
    }
    area_count = stats.areas;

    if (mmap_unmap(space, small, 0) == 0) {
        return mmap_fail("edge_unmap_zero");
    }
    if (mmap_fork(space, space) == 0) {
        return mmap_fail("edge_fork_self");
    }
    if (mmap_fork(space, empty_child) == 0) {
        return mmap_fail("edge_fork_nonempty_child");
    }
    if (mmap_reclaim(space, 0, &slot) == 0) {
        return mmap_fail("edge_reclaim_null");
    }
    if (mmap_reclaim(space, (void *)(uintptr_t)0xDEAD0000ULL, &slot) == 0) {
        return mmap_fail("edge_reclaim_out_of_range");
    }
    if (mmap_reclaim(space, large, &slot) == 0) {
        return mmap_fail("edge_reclaim_unmapped");
    }
    if (stats.areas != area_count) {
        return mmap_fail("edge_stats_changed");
    }

    serial_puts("RBOS_L2_MMAP_EDGE_OK\n");

    if (mmap_space_destroy(space) != 0 ||
        mmap_space_destroy(empty_child) != 0 ||
        mmap_space_destroy(empty_parent) != 0) {
        return mmap_fail("edge_destroy");
    }

    return 0;
}

static int mmap_test_exhaustion(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *first;
    volatile uint8_t *second;
    volatile uint8_t *third;
    uint64_t phys = 0;
    uint32_t slot = 0;

    if (space == 0) {
        return mmap_fail("exhaust_space");
    }

    first = (volatile uint8_t *)mmap_anon(space,
                                          MMAP_MAX_PAGES * MMAP_PAGE_SIZE,
                                          MMAP_PROT_READ |
                                              MMAP_PROT_WRITE |
                                              MMAP_MAP_ANONYMOUS |
                                              MMAP_MAP_PRIVATE);
    second = (volatile uint8_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                           MMAP_PROT_READ |
                                               MMAP_PROT_WRITE |
                                               MMAP_MAP_ANONYMOUS |
                                               MMAP_MAP_PRIVATE);
    third = (volatile uint8_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                          MMAP_PROT_READ |
                                              MMAP_PROT_WRITE |
                                              MMAP_MAP_ANONYMOUS |
                                              MMAP_MAP_PRIVATE);
    if (first == 0 || second == 0 || third == 0) {
        return mmap_fail("exhaust_map");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("exhaust_bind");
    }

    for (uint32_t page = 0; page < MMAP_MAX_PAGES; ++page) {
        first[page * MMAP_PAGE_SIZE] = (uint8_t)page;
    }
    second[0] = 0x22;

    for (uint32_t page = 0; page < MMAP_MAX_PAGES; ++page) {
        if (mmap_reclaim(space,
                         (void *)(uintptr_t)(first + page * MMAP_PAGE_SIZE),
                         &slot) != 0) {
            return mmap_fail("exhaust_reclaim");
        }
    }
    if (mmap_reclaim(space, (void *)(uintptr_t)second, &slot) == 0) {
        return mmap_fail("exhaust_swap_accept");
    }
    if (vmm_translate((uint64_t)(uintptr_t)second, &phys) == 0) {
        return mmap_fail("exhaust_swap_lost");
    }

    inject_frame_at = 0;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)third,
                               MMAP_FAULT_WRITE) == 0) {
        inject_reset();
        return mmap_fail("exhaust_frame_accept");
    }
    inject_reset();
    if (vmm_translate((uint64_t)(uintptr_t)third, &phys) != 0) {
        return mmap_fail("exhaust_frame_mapped");
    }
    third[0] = 0x44;
    if (third[0] != 0x44) {
        return mmap_fail("exhaust_frame_retry");
    }

    serial_puts("RBOS_L2_MMAP_EXHAUST_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("exhaust_destroy");
    }

    return 0;
}

static int mmap_test_recovery(void)
{
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint64_t *window;
    volatile uint64_t *child_window;
    uint64_t index = MMAP_PAGE_SIZE / sizeof(uint64_t);
    uint64_t old_phys = 0;
    uint64_t phys = 0;
    uint64_t flags = 0;

    if (parent == 0 || child == 0) {
        return mmap_fail("recovery_space");
    }
    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("recovery_bind_parent");
    }

    window = (volatile uint64_t *)mmap_anon(parent, 2 * MMAP_PAGE_SIZE,
                                            MMAP_PROT_READ |
                                                MMAP_PROT_WRITE |
                                                MMAP_MAP_ANONYMOUS |
                                                MMAP_MAP_PRIVATE);
    if (window == 0) {
        return mmap_fail("recovery_map");
    }
    window[0] = 0x1111111111111111ULL;
    window[index] = 0x2222222222222222ULL;
    if (vmm_translate((uint64_t)(uintptr_t)window, &old_phys) == 0) {
        return mmap_fail("recovery_parent_map");
    }
    if (mmap_fork(parent, child) != 0) {
        return mmap_fail("recovery_fork");
    }

    inject_frame_at = 0;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)window,
                               MMAP_FAULT_PRESENT |
                                   MMAP_FAULT_WRITE) == 0) {
        inject_reset();
        return mmap_fail("recovery_cow_accept");
    }
    inject_reset();

    phys = 0;
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) == 0 ||
        phys != old_phys) {
        return mmap_fail("recovery_cow_pte");
    }
    if (window[0] != 0x1111111111111111ULL) {
        return mmap_fail("recovery_cow_data");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)window, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) != 0) {
        return mmap_fail("recovery_cow_writable");
    }

    window[0] = 0x3333333333333333ULL;
    phys = 0;
    if (vmm_translate((uint64_t)(uintptr_t)window, &phys) == 0 ||
        phys == old_phys) {
        return mmap_fail("recovery_cow_retry");
    }
    if (window[0] != 0x3333333333333333ULL) {
        return mmap_fail("recovery_cow_retry_data");
    }
    child_window = (volatile uint64_t *)mmap_area_base(child, 0);
    if (child_window == 0 ||
        child_window[0] != 0x1111111111111111ULL) {
        return mmap_fail("recovery_cow_child");
    }

    if (mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(parent) != 0) {
        return mmap_fail("recovery_cow_destroy");
    }

    parent = mmap_space_create();
    child = mmap_space_create();
    if (parent == 0 || child == 0) {
        return mmap_fail("recovery_fork_space");
    }
    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("recovery_fork_bind");
    }

    window = (volatile uint64_t *)mmap_anon(parent, 2 * MMAP_PAGE_SIZE,
                                            MMAP_PROT_READ |
                                                MMAP_PROT_WRITE |
                                                MMAP_MAP_ANONYMOUS |
                                                MMAP_MAP_PRIVATE);
    if (window == 0) {
        return mmap_fail("recovery_fork_map");
    }
    window[0] = 0xAAAAAAAAAAAAAAAAULL;
    window[index] = 0xBBBBBBBBBBBBBBBBULL;

    inject_protect_at = 1;
    if (mmap_fork(parent, child) == 0) {
        inject_reset();
        return mmap_fail("recovery_fork_accept");
    }
    inject_reset();

    if (vmm_query_page((uint64_t)(uintptr_t)window, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) == 0 ||
        window[0] != 0xAAAAAAAAAAAAAAAAULL) {
        return mmap_fail("recovery_fork_page0");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)window + MMAP_PAGE_SIZE, &phys,
                       &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) == 0 ||
        window[index] != 0xBBBBBBBBBBBBBBBBULL) {
        return mmap_fail("recovery_fork_page1");
    }
    if (mmap_area_base(child, 0) != 0) {
        return mmap_fail("recovery_fork_child_dirty");
    }

    if (mmap_fork(parent, child) != 0) {
        return mmap_fail("recovery_fork_retry");
    }
    window[0] = 0xCCCCCCCCCCCCCCCCULL;
    if (window[0] != 0xCCCCCCCCCCCCCCCCULL) {
        return mmap_fail("recovery_fork_retry_data");
    }
    child_window = (volatile uint64_t *)mmap_area_base(child, 0);
    if (child_window == 0 ||
        child_window[0] != 0xAAAAAAAAAAAAAAAAULL) {
        return mmap_fail("recovery_fork_child_isolate");
    }

    serial_puts("RBOS_L2_MMAP_RECOVERY_OK\n");

    if (mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(parent) != 0) {
        return mmap_fail("recovery_fork_destroy");
    }

    return 0;
}

static int mmap_test_capacity(void)
{
    struct mmap_space *space = mmap_space_create();
    struct mmap_space *second = mmap_space_create();
    struct mmap_space *reuse;
    void *areas[MMAP_MAX_AREAS];
    volatile uint8_t *extra;
    void *first;
    void *current;

    if (space == 0 || second == 0) {
        return mmap_fail("capacity_space");
    }

    for (uint32_t area = 0; area < MMAP_MAX_AREAS; ++area) {
        areas[area] = mmap_anon(space, MMAP_MAX_PAGES * MMAP_PAGE_SIZE,
                                MMAP_PROT_READ | MMAP_PROT_WRITE |
                                    MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
        if (areas[area] == 0) {
            return mmap_fail("capacity_area");
        }
    }

    extra = (volatile uint8_t *)mmap_anon(second, MMAP_PAGE_SIZE,
                                          MMAP_PROT_READ |
                                              MMAP_PROT_WRITE |
                                              MMAP_MAP_ANONYMOUS |
                                              MMAP_MAP_PRIVATE);
    if (extra == 0) {
        return mmap_fail("capacity_extra");
    }

    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("capacity_bind_first");
    }
    for (uint32_t area = 0; area < MMAP_MAX_AREAS; ++area) {
        volatile uint8_t *window = (volatile uint8_t *)areas[area];

        for (uint32_t page = 0; page < MMAP_MAX_PAGES; ++page) {
            window[page * MMAP_PAGE_SIZE] = (uint8_t)page;
        }
    }
    if (mmap_set_current_space(second) != 0) {
        return mmap_fail("capacity_bind_second");
    }
    extra[0] = 0x55;
    if (extra[0] != 0x55) {
        return mmap_fail("capacity_extra_data");
    }

    serial_puts("RBOS_L2_MMAP_CAPACITY_OK PAGES=");
    serial_write_hex((uint64_t)(MMAP_MAX_AREAS * MMAP_MAX_PAGES + 1ULL));
    serial_puts("\n");

    if (mmap_space_destroy(second) != 0 ||
        mmap_space_destroy(space) != 0) {
        return mmap_fail("capacity_destroy");
    }

    reuse = mmap_space_create();
    if (reuse == 0) {
        return mmap_fail("capacity_reuse_space");
    }
    if (mmap_set_current_space(reuse) != 0) {
        return mmap_fail("capacity_reuse_bind");
    }

    first = mmap_anon(reuse, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE |
                          MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (first == 0) {
        return mmap_fail("capacity_reuse_first");
    }
    ((volatile uint8_t *)first)[0] = 0x66;
    if (mmap_unmap(reuse, first, MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("capacity_reuse_unmap");
    }

    for (uint32_t cycle = 0; cycle < 64; ++cycle) {
        current = mmap_anon(reuse, MMAP_PAGE_SIZE,
                            MMAP_PROT_READ | MMAP_PROT_WRITE |
                                MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
        if (current == 0 || current != first) {
            return mmap_fail("capacity_reuse_address");
        }
        ((volatile uint8_t *)current)[0] = (uint8_t)cycle;
        if (mmap_unmap(reuse, current, MMAP_PAGE_SIZE) != 0) {
            return mmap_fail("capacity_reuse_cycle");
        }
    }

    if (mmap_space_destroy(reuse) != 0) {
        return mmap_fail("capacity_reuse_destroy");
    }

    return 0;
}

static int mmap_test_binding(void)
{
    struct mmap_space *first = mmap_space_create();
    struct mmap_space *second = mmap_space_create();
    void *first_page;
    void *second_page;
    void *pending_first;
    void *pending_second;
    uint64_t before;
    uint64_t phys = 0;

    if (first == 0 || second == 0) {
        return mmap_fail("binding_space");
    }

    first_page = mmap_anon(first, MMAP_PAGE_SIZE,
                           MMAP_PROT_READ | MMAP_PROT_WRITE |
                               MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    second_page = mmap_anon(second, MMAP_PAGE_SIZE,
                            MMAP_PROT_READ | MMAP_PROT_WRITE |
                                MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    pending_first = mmap_anon(first, MMAP_PAGE_SIZE,
                              MMAP_PROT_READ | MMAP_PROT_WRITE |
                                  MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    pending_second = mmap_anon(second, MMAP_PAGE_SIZE,
                               MMAP_PROT_READ | MMAP_PROT_WRITE |
                                   MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (first_page == 0 || second_page == 0 || pending_first == 0 ||
        pending_second == 0) {
        return mmap_fail("binding_map");
    }

    if (mmap_set_current_space(first) != 0) {
        return mmap_fail("binding_first");
    }
    before = stats.demand_faults;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)pending_second, 0) == 0) {
        return mmap_fail("binding_cross_accept");
    }
    if (vmm_translate((uint64_t)(uintptr_t)pending_second, &phys) != 0) {
        return mmap_fail("binding_cross_mapped");
    }
    if (stats.demand_faults != before) {
        return mmap_fail("binding_cross_stats");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)pending_first, 0) != 0) {
        return mmap_fail("binding_first_fault");
    }

    if (mmap_set_current_space(second) != 0) {
        return mmap_fail("binding_second");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)pending_second, 0) != 0) {
        return mmap_fail("binding_second_fault");
    }
    if (mmap_set_current_space(0) != 0) {
        return mmap_fail("binding_clear");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)first_page, 0) == 0) {
        return mmap_fail("binding_unbound_accept");
    }

    serial_puts("RBOS_L2_MMAP_BINDING_OK\n");

    if (mmap_space_destroy(first) != 0 ||
        mmap_space_destroy(second) != 0) {
        return mmap_fail("binding_destroy");
    }

    return 0;
}

static int mmap_test_protection(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint64_t *read_only;
    volatile uint64_t *executable;
    volatile uint64_t *writable;
    volatile uint64_t *read_only_phys;
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t before;
    int nx = vmm_nx_supported();

    if (space == 0) {
        return mmap_fail("prot_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("prot_bind");
    }

    read_only = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                               MMAP_PROT_READ |
                                                   MMAP_MAP_ANONYMOUS |
                                                   MMAP_MAP_PRIVATE);
    executable = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                                MMAP_PROT_READ |
                                                    MMAP_PROT_EXEC |
                                                    MMAP_MAP_ANONYMOUS |
                                                    MMAP_MAP_PRIVATE);
    writable = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                              MMAP_PROT_READ |
                                                  MMAP_PROT_WRITE |
                                                  MMAP_MAP_ANONYMOUS |
                                                  MMAP_MAP_PRIVATE);
    if (read_only == 0 || executable == 0 || writable == 0) {
        return mmap_fail("prot_map");
    }

    before = stats.demand_faults;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)read_only, 0) != 0) {
        return mmap_fail("prot_read_fault");
    }
    if (stats.demand_faults != before + 1ULL || read_only[0] != 0ULL) {
        return mmap_fail("prot_read_data");
    }
    if (vmm_query_page((uint64_t)(uintptr_t)read_only, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_USER) == 0 ||
        (flags & VMM_FLAG_WRITABLE) != 0 ||
        (nx != 0 && (flags & VMM_FLAG_NX) == 0)) {
        return mmap_fail("prot_read_flags");
    }
    read_only_phys = (volatile uint64_t *)(uintptr_t)phys;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)read_only,
                               MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE) == 0) {
        return mmap_fail("prot_write_accept");
    }
    if (read_only_phys[0] != 0ULL) {
        return mmap_fail("prot_write_changed");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)read_only, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) != 0) {
        return mmap_fail("prot_write_flags");
    }

    if (mmap_handle_page_fault((uint64_t)(uintptr_t)executable, 0) != 0 ||
        executable[0] != 0ULL) {
        return mmap_fail("prot_exec_fault");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)executable, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_NX) != 0 ||
        (flags & VMM_FLAG_WRITABLE) != 0) {
        return mmap_fail("prot_exec_flags");
    }

    if (mmap_handle_page_fault((uint64_t)(uintptr_t)writable, 0) != 0) {
        return mmap_fail("prot_rw_fault");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)writable, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) == 0 ||
        (nx != 0 && (flags & VMM_FLAG_NX) == 0)) {
        return mmap_fail("prot_rw_flags");
    }
    writable[0] = 0x5151515151515151ULL;
    if (writable[0] != 0x5151515151515151ULL) {
        return mmap_fail("prot_rw_data");
    }

    serial_puts("RBOS_L2_MMAP_PROT_OK NX=");
    serial_write_hex((uint64_t)(unsigned int)nx);
    serial_puts("\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("prot_destroy");
    }

    return 0;
}

static int mmap_test_inject(void)
{
    struct mmap_space *space = mmap_space_create();
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint64_t *pending;
    volatile uint64_t *swapped;
    volatile uint64_t *parent_window;
    volatile uint64_t *child_window;
    uint64_t index = MMAP_PAGE_SIZE / sizeof(uint64_t);
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t free_before;
    uint64_t areas_before;
    uint64_t shared_before;
    uint32_t slot = 0;
    uint32_t slots_before;

    if (space == 0 || parent == 0 || child == 0) {
        return mmap_fail("inject_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("inject_bind");
    }

    pending = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                             MMAP_PROT_READ |
                                                 MMAP_PROT_WRITE |
                                                 MMAP_MAP_ANONYMOUS |
                                                 MMAP_MAP_PRIVATE);
    if (pending == 0) {
        return mmap_fail("inject_pending_map");
    }
    free_before = pmm_free_frames();
    inject_map_at = 0;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)pending, 0) == 0) {
        inject_reset();
        return mmap_fail("inject_demand_accept");
    }
    inject_reset();
    if (pmm_free_frames() != free_before ||
        vmm_translate((uint64_t)(uintptr_t)pending, &phys) != 0) {
        return mmap_fail("inject_demand_rollback");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)pending, 0) != 0) {
        return mmap_fail("inject_demand_retry");
    }
    pending[0] = 0xDEADBEEFDEADBEEFULL;
    if (pending[0] != 0xDEADBEEFDEADBEEFULL) {
        return mmap_fail("inject_demand_data");
    }

    swapped = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                             MMAP_PROT_READ |
                                                 MMAP_PROT_WRITE |
                                                 MMAP_MAP_ANONYMOUS |
                                                 MMAP_MAP_PRIVATE);
    if (swapped == 0) {
        return mmap_fail("inject_swap_map");
    }
    swapped[0] = 0xCAFEBABECAFEBABEULL;
    if (mmap_reclaim(space, (void *)(uintptr_t)swapped, &slot) != 0) {
        return mmap_fail("inject_swap_reclaim");
    }
    slots_before = swap_slots_used();
    free_before = pmm_free_frames();
    inject_map_at = 0;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)swapped, 0) == 0) {
        inject_reset();
        return mmap_fail("inject_swap_accept");
    }
    inject_reset();
    if (pmm_free_frames() != free_before ||
        swap_slots_used() != slots_before ||
        vmm_translate((uint64_t)(uintptr_t)swapped, &phys) != 0) {
        return mmap_fail("inject_swap_rollback");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)swapped, 0) != 0) {
        return mmap_fail("inject_swap_retry");
    }
    if (swapped[0] != 0xCAFEBABECAFEBABEULL ||
        swap_slots_used() + 1U != slots_before) {
        return mmap_fail("inject_swap_data");
    }

    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("inject_parent_bind");
    }
    parent_window = (volatile uint64_t *)mmap_anon(parent, 2 * MMAP_PAGE_SIZE,
                                                  MMAP_PROT_READ |
                                                      MMAP_PROT_WRITE |
                                                      MMAP_MAP_ANONYMOUS |
                                                      MMAP_MAP_PRIVATE);
    if (parent_window == 0) {
        return mmap_fail("inject_parent_map");
    }
    parent_window[0] = 0x1111111111111111ULL;
    parent_window[index] = 0x2222222222222222ULL;
    areas_before = stats.areas;
    shared_before = stats.frames_shared;
    inject_map_at = 1;
    if (mmap_fork(parent, child) == 0) {
        inject_reset();
        return mmap_fail("inject_fork_accept");
    }
    inject_reset();
    if (mmap_area_base(child, 0) != 0 ||
        stats.areas != areas_before ||
        stats.frames_shared != shared_before) {
        return mmap_fail("inject_fork_rollback");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)parent_window, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) == 0 ||
        parent_window[0] != 0x1111111111111111ULL) {
        return mmap_fail("inject_fork_parent0");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)parent_window + MMAP_PAGE_SIZE,
                       &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) == 0 ||
        parent_window[index] != 0x2222222222222222ULL) {
        return mmap_fail("inject_fork_parent1");
    }
    if (mmap_fork(parent, child) != 0) {
        return mmap_fail("inject_fork_retry");
    }
    child_window = (volatile uint64_t *)mmap_area_base(child, 0);
    if (child_window == 0 ||
        child_window[0] != 0x1111111111111111ULL ||
        child_window[index] != 0x2222222222222222ULL) {
        return mmap_fail("inject_fork_child_data");
    }

    serial_puts("RBOS_L2_MMAP_INJECT_OK\n");

    if (mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(parent) != 0 ||
        mmap_space_destroy(space) != 0) {
        return mmap_fail("inject_destroy");
    }

    return 0;
}

static int mmap_test_lifecycle(void)
{
    struct mmap_space *swap_parent = mmap_space_create();
    struct mmap_space *swap_child = mmap_space_create();
    struct mmap_space *swap_space = mmap_space_create();
    struct mmap_space *cow_parent = mmap_space_create();
    struct mmap_space *cow_child = mmap_space_create();
    volatile uint64_t *page;
    volatile uint64_t *child_page;
    void *parent_base;
    uint64_t phys = 0;
    uint64_t shared_phys = 0;
    uint64_t area_before;
    uint32_t slot = 0;
    uint32_t slots_before;

    if (swap_parent == 0 || swap_child == 0 || swap_space == 0 ||
        cow_parent == 0 || cow_child == 0) {
        return mmap_fail("life_space");
    }

    if (mmap_set_current_space(swap_parent) != 0) {
        return mmap_fail("life_swap_bind");
    }
    page = (volatile uint64_t *)mmap_anon(swap_parent, MMAP_PAGE_SIZE,
                                          MMAP_PROT_READ |
                                              MMAP_PROT_WRITE |
                                              MMAP_MAP_ANONYMOUS |
                                              MMAP_MAP_PRIVATE);
    if (page == 0) {
        return mmap_fail("life_swap_map");
    }
    page[0] = 0x1234567812345678ULL;
    if (mmap_reclaim(swap_parent, (void *)(uintptr_t)page, &slot) != 0) {
        return mmap_fail("life_swap_reclaim");
    }
    slots_before = swap_slots_used();
    if (mmap_fork(swap_parent, swap_child) != 0) {
        return mmap_fail("life_swap_fork");
    }
    if (swap_slots_used() != slots_before + 1U) {
        return mmap_fail("life_swap_slot_copy");
    }
    child_page = (volatile uint64_t *)mmap_area_base(swap_child, 0);
    if (child_page == 0 ||
        vmm_translate((uint64_t)(uintptr_t)child_page, &phys) != 0) {
        return mmap_fail("life_swap_child_pending");
    }
    if (mmap_space_destroy(swap_parent) != 0 ||
        swap_slots_used() != slots_before) {
        return mmap_fail("life_swap_parent_destroy");
    }
    if (mmap_set_current_space(swap_child) != 0 ||
        mmap_handle_page_fault((uint64_t)(uintptr_t)child_page, 0) != 0) {
        return mmap_fail("life_swap_survivor");
    }
    if (swap_slots_used() + 1U != slots_before ||
        child_page[0] != 0x1234567812345678ULL) {
        return mmap_fail("life_swap_data");
    }
    if (mmap_reclaim(swap_child, (void *)(uintptr_t)child_page, &slot) != 0 ||
        swap_slots_used() != slots_before) {
        return mmap_fail("life_swap_second_reclaim");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)child_page, 0) != 0 ||
        swap_slots_used() + 1U != slots_before ||
        child_page[0] != 0x1234567812345678ULL) {
        return mmap_fail("life_swap_second_data");
    }
    if (mmap_space_destroy(swap_child) != 0) {
        return mmap_fail("life_swap_child_destroy");
    }

    if (mmap_set_current_space(swap_space) != 0) {
        return mmap_fail("life_unmap_bind");
    }
    page = (volatile uint64_t *)mmap_anon(swap_space, MMAP_PAGE_SIZE,
                                          MMAP_PROT_READ |
                                              MMAP_PROT_WRITE |
                                              MMAP_MAP_ANONYMOUS |
                                              MMAP_MAP_PRIVATE);
    if (page == 0) {
        return mmap_fail("life_unmap_map");
    }
    page[0] = 0x8765432187654321ULL;
    if (mmap_reclaim(swap_space, (void *)(uintptr_t)page, &slot) != 0) {
        return mmap_fail("life_unmap_reclaim");
    }
    slots_before = swap_slots_used();
    area_before = stats.areas;
    if (mmap_unmap(swap_space, (void *)(uintptr_t)page, MMAP_PAGE_SIZE) != 0 ||
        swap_slots_used() + 1U != slots_before ||
        stats.areas + 1ULL != area_before ||
        vmm_translate((uint64_t)(uintptr_t)page, &phys) != 0) {
        return mmap_fail("life_unmap_swapped");
    }
    if (mmap_space_destroy(swap_space) != 0) {
        return mmap_fail("life_unmap_destroy");
    }

    if (mmap_set_current_space(cow_parent) != 0) {
        return mmap_fail("life_cow_bind");
    }
    page = (volatile uint64_t *)mmap_anon(cow_parent, MMAP_PAGE_SIZE,
                                          MMAP_PROT_READ |
                                              MMAP_PROT_WRITE |
                                              MMAP_MAP_ANONYMOUS |
                                              MMAP_MAP_PRIVATE);
    if (page == 0) {
        return mmap_fail("life_cow_map");
    }
    page[0] = 0xAAAABBBBCCCCDDDDULL;
    if (vmm_translate((uint64_t)(uintptr_t)page, &shared_phys) == 0) {
        return mmap_fail("life_cow_present");
    }
    if (mmap_fork(cow_parent, cow_child) != 0) {
        return mmap_fail("life_cow_fork");
    }
    child_page = (volatile uint64_t *)mmap_area_base(cow_child, 0);
    parent_base = mmap_area_base(cow_parent, 0);
    if (child_page == 0 || parent_base == 0 ||
        cow_refs(shared_phys) != 2U ||
        pmm_frame_is_used(shared_phys) == 0) {
        return mmap_fail("life_cow_shared");
    }
    if (mmap_unmap(cow_parent, parent_base, MMAP_PAGE_SIZE) != 0 ||
        vmm_translate((uint64_t)(uintptr_t)parent_base, &phys) != 0 ||
        cow_refs(shared_phys) != 1U ||
        pmm_frame_is_used(shared_phys) == 0 ||
        child_page[0] != 0xAAAABBBBCCCCDDDDULL) {
        return mmap_fail("life_cow_unmap");
    }
    if (mmap_set_current_space(cow_child) != 0) {
        return mmap_fail("life_cow_child_bind");
    }
    child_page[0] = 0xDDDDCCCCBBBBAAAAULL;
    if (child_page[0] != 0xDDDDCCCCBBBBAAAAULL) {
        return mmap_fail("life_cow_write");
    }
    if (mmap_space_destroy(cow_child) != 0 ||
        pmm_frame_is_used(shared_phys) != 0) {
        return mmap_fail("life_cow_child_destroy");
    }
    if (mmap_space_destroy(cow_parent) != 0) {
        return mmap_fail("life_cow_parent_destroy");
    }

    serial_puts("RBOS_L2_MMAP_LIFECYCLE_OK\n");

    return 0;
}

static int mmap_test_resource(void)
{
    struct mmap_space *held[MMAP_MAX_SPACES];
    struct mmap_space *space;
    void *areas[MMAP_MAX_AREAS];
    void *page;
    void *region;
    void *hole;
    uint32_t existing = (uint32_t)stats.spaces;
    uint32_t reclaimed = MMAP_MAX_SPACES;
    uint64_t area_count;
    uint32_t flags = MMAP_PROT_READ | MMAP_PROT_WRITE |
                     MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE;

    for (uint32_t index = 0; index < MMAP_MAX_SPACES; ++index) {
        held[index] = 0;
    }

    for (uint32_t index = 0; index < MMAP_MAX_SPACES; ++index) {
        held[index] = mmap_space_create();
        if (existing + index < MMAP_MAX_SPACES) {
            if (held[index] == 0) {
                return mmap_fail("resource_space_create");
            }
            reclaimed = index;
        } else if (held[index] != 0) {
            return mmap_fail("resource_space_overflow");
        }
    }
    if (mmap_space_create() != 0) {
        return mmap_fail("resource_space_extra");
    }
    if (reclaimed >= MMAP_MAX_SPACES || mmap_space_destroy(held[reclaimed]) != 0) {
        return mmap_fail("resource_space_release");
    }
    held[reclaimed] = mmap_space_create();
    if (held[reclaimed] == 0) {
        return mmap_fail("resource_space_reuse");
    }
    for (uint32_t index = 0; index < MMAP_MAX_SPACES; ++index) {
        if (held[index] != 0 && mmap_space_destroy(held[index]) != 0) {
            return mmap_fail("resource_space_destroy");
        }
    }

    space = mmap_space_create();
    if (space == 0) {
        return mmap_fail("resource_area_space");
    }
    for (uint32_t index = 0; index < MMAP_MAX_AREAS; ++index) {
        areas[index] = mmap_anon(space, MMAP_PAGE_SIZE, flags);
        if (areas[index] == 0) {
            return mmap_fail("resource_area_create");
        }
    }
    if (mmap_anon(space, MMAP_PAGE_SIZE, flags) != 0) {
        return mmap_fail("resource_area_extra");
    }
    if (mmap_unmap(space, areas[0], MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("resource_area_release");
    }
    page = mmap_anon(space, MMAP_PAGE_SIZE, flags);
    if (page != areas[0]) {
        return mmap_fail("resource_area_reuse");
    }

    if (mmap_unmap(space, areas[1], MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("resource_hole_release");
    }
    region = mmap_anon(space, 3 * MMAP_PAGE_SIZE, flags);
    if (region == 0) {
        return mmap_fail("resource_hole_region");
    }
    if (mmap_unmap(space, (void *)(uintptr_t)((uint8_t *)region + MMAP_PAGE_SIZE),
                   MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("resource_hole_unmap");
    }
    area_count = stats.areas;
    hole = mmap_anon(space, MMAP_PAGE_SIZE, flags);
    if (hole != (void *)(uintptr_t)((uint8_t *)region + MMAP_PAGE_SIZE) ||
        stats.areas != area_count) {
        return mmap_fail("resource_hole_reuse");
    }

    serial_puts("RBOS_L2_MMAP_RESOURCE_OK SPACES=");
    serial_write_hex((uint64_t)MMAP_MAX_SPACES);
    serial_puts(" AREAS=");
    serial_write_hex((uint64_t)MMAP_MAX_AREAS);
    serial_puts("\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("resource_destroy");
    }

    return 0;
}

static int mmap_test_user_faults(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint64_t *read_only;
    volatile uint64_t *non_exec;
    uint64_t fault_addr = 0;
    uint64_t fault_error = 0;
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t demands;
    uint64_t cows;

    if (space == 0) {
        return mmap_fail("userfault_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("userfault_bind");
    }

    read_only = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                               MMAP_PROT_READ |
                                                   MMAP_MAP_ANONYMOUS |
                                                   MMAP_MAP_PRIVATE);
    if (read_only == 0) {
        return mmap_fail("userfault_map");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)read_only, 0) != 0) {
        return mmap_fail("userfault_demand");
    }

    demands = stats.demand_faults;
    cows = stats.cow_faults;
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)read_only,
                              GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return mmap_fail("userfault_readonly_survive");
    }
    if (fault_addr != (uint64_t)(uintptr_t)read_only ||
        (fault_error & (MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE |
                        MMAP_FAULT_USER)) !=
            (MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE | MMAP_FAULT_USER)) {
        return mmap_fail("userfault_readonly_code");
    }
    if (read_only[0] != 0ULL || stats.demand_faults != demands ||
        stats.cow_faults != cows) {
        return mmap_fail("userfault_readonly_state");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)read_only, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) != 0) {
        return mmap_fail("userfault_readonly_pte");
    }

    if (vmm_nx_supported() != 0) {
        non_exec = (volatile uint64_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                                  MMAP_PROT_READ |
                                                      MMAP_MAP_ANONYMOUS |
                                                      MMAP_MAP_PRIVATE);
        if (non_exec == 0) {
            return mmap_fail("userfault_nx_map");
        }
        if (mmap_handle_page_fault((uint64_t)(uintptr_t)non_exec, 0) != 0) {
            return mmap_fail("userfault_nx_demand");
        }
        demands = stats.demand_faults;
        cows = stats.cow_faults;
        if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)non_exec,
                                  GDT_RING3_FAULT_FETCH, &fault_addr,
                                  &fault_error) != 0) {
            return mmap_fail("userfault_nx_survive");
        }
        if (fault_addr != (uint64_t)(uintptr_t)non_exec ||
            (fault_error & (MMAP_FAULT_PRESENT | MMAP_FAULT_INSTRUCTION |
                            MMAP_FAULT_USER)) !=
                (MMAP_FAULT_PRESENT | MMAP_FAULT_INSTRUCTION |
                 MMAP_FAULT_USER)) {
            return mmap_fail("userfault_nx_code");
        }
        if (stats.demand_faults != demands || stats.cow_faults != cows) {
            return mmap_fail("userfault_nx_state");
        }
    }

    demands = stats.demand_faults;
    if (gdt_ring3_fault_probe(0, GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return mmap_fail("userfault_unmapped_survive");
    }
    if (fault_addr != 0ULL || (fault_error & MMAP_FAULT_USER) == 0) {
        return mmap_fail("userfault_unmapped_code");
    }
    if (stats.demand_faults != demands) {
        return mmap_fail("userfault_unmapped_state");
    }

    serial_puts("RBOS_L2_MMAP_USER_FAULT_RECOVER_OK NX=");
    serial_write_hex((uint64_t)vmm_nx_supported());
    serial_puts("\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("userfault_destroy");
    }

    return 0;
}

static int mmap_test_malformed_faults(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *base;
    uint8_t *page0;
    uint8_t *page1;
    uint8_t *page2;
    uint64_t phys = 0;
    uint64_t demands;
    uint32_t slot = 0;

    if (space == 0) {
        return mmap_fail("malformed_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("malformed_bind");
    }

    base = (volatile uint8_t *)mmap_anon(space, 4 * MMAP_PAGE_SIZE,
                                         MMAP_PROT_READ | MMAP_PROT_WRITE |
                                             MMAP_MAP_ANONYMOUS |
                                             MMAP_MAP_PRIVATE);
    if (base == 0) {
        return mmap_fail("malformed_map");
    }
    page0 = (uint8_t *)(uintptr_t)base;
    page1 = page0 + MMAP_PAGE_SIZE;
    page2 = page0 + 2 * MMAP_PAGE_SIZE;

    demands = stats.demand_faults;
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)page0,
                               MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE) == 0 ||
        mmap_handle_page_fault((uint64_t)(uintptr_t)page0,
                               MMAP_FAULT_RESERVED) == 0 ||
        mmap_handle_page_fault((uint64_t)(uintptr_t)page0,
                               MMAP_FAULT_INSTRUCTION) == 0 ||
        mmap_handle_page_fault((uint64_t)(uintptr_t)page0,
                               MMAP_FAULT_INSTRUCTION |
                                   MMAP_FAULT_PRESENT) == 0) {
        return mmap_fail("malformed_unmapped");
    }
    if (stats.demand_faults != demands ||
        vmm_translate((uint64_t)(uintptr_t)page0, &phys) != 0) {
        return mmap_fail("malformed_unmapped_state");
    }

    if (mmap_handle_page_fault((uint64_t)(uintptr_t)page1,
                               MMAP_FAULT_WRITE) != 0) {
        return mmap_fail("malformed_swap_prepare");
    }
    if (mmap_reclaim(space, page1, &slot) != 0) {
        return mmap_fail("malformed_swap_reclaim");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)page1,
                               MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE) == 0) {
        return mmap_fail("malformed_swapped");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)page1,
                               MMAP_FAULT_INSTRUCTION | MMAP_FAULT_PRESENT) ==
        0) {
        return mmap_fail("malformed_swapped_fetch");
    }

    if (mmap_handle_page_fault((uint64_t)(uintptr_t)page2,
                               MMAP_FAULT_WRITE) != 0) {
        return mmap_fail("malformed_retire_prepare");
    }
    if (mmap_unmap(space, page2, MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("malformed_retire");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)page2,
                               MMAP_FAULT_PRESENT | MMAP_FAULT_WRITE) == 0 ||
        mmap_handle_page_fault((uint64_t)(uintptr_t)page2,
                               MMAP_FAULT_WRITE) == 0 ||
        mmap_reclaim(space, page2, &slot) == 0) {
        return mmap_fail("malformed_retired");
    }

    serial_puts("RBOS_L2_MMAP_MALFORMED_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("malformed_destroy");
    }

    return 0;
}

static int mmap_test_fork_children(void)
{
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    struct mmap_space *grand = mmap_space_create();
    volatile uint64_t *page;
    uint64_t shared = 0;
    uint64_t phys = 0;
    void *parent_base;
    void *child_base;
    void *grand_base;

    if (parent == 0 || child == 0 || grand == 0) {
        return mmap_fail("tree_space");
    }
    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("tree_bind_parent");
    }

    page = (volatile uint64_t *)mmap_anon(parent, MMAP_PAGE_SIZE,
                                         MMAP_PROT_READ | MMAP_PROT_WRITE |
                                             MMAP_MAP_ANONYMOUS |
                                             MMAP_MAP_PRIVATE);
    if (page == 0) {
        return mmap_fail("tree_map");
    }
    page[0] = 0x1111111111111111ULL;
    if (vmm_translate((uint64_t)(uintptr_t)page, &shared) == 0) {
        return mmap_fail("tree_present");
    }
    if (mmap_fork(parent, child) != 0 || mmap_fork(child, grand) != 0) {
        return mmap_fail("tree_fork");
    }
    if (cow_refs(shared) != 3U) {
        return mmap_fail("tree_refs3");
    }

    parent_base = mmap_area_base(parent, 0);
    child_base = mmap_area_base(child, 0);
    grand_base = mmap_area_base(grand, 0);
    if (parent_base == 0 || child_base == 0 || grand_base == 0 ||
        parent_base == child_base || child_base == grand_base) {
        return mmap_fail("tree_bases");
    }

    if (mmap_set_current_space(child) != 0) {
        return mmap_fail("tree_bind_child");
    }
    ((volatile uint64_t *)child_base)[0] = 0x2222222222222222ULL;
    if (cow_refs(shared) != 2U ||
        ((volatile uint64_t *)child_base)[0] != 0x2222222222222222ULL) {
        return mmap_fail("tree_child_split");
    }

    if (mmap_set_current_space(grand) != 0) {
        return mmap_fail("tree_bind_grand");
    }
    ((volatile uint64_t *)grand_base)[0] = 0x3333333333333333ULL;
    if (cow_refs(shared) != 1U ||
        ((volatile uint64_t *)grand_base)[0] != 0x3333333333333333ULL) {
        return mmap_fail("tree_grand_split");
    }

    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("tree_rebind_parent");
    }
    ((volatile uint64_t *)parent_base)[0] = 0x4444444444444444ULL;
    if (cow_refs(shared) != 1U ||
        pmm_frame_is_used(shared) == 0 ||
        ((volatile uint64_t *)parent_base)[0] != 0x4444444444444444ULL ||
        ((volatile uint64_t *)child_base)[0] != 0x2222222222222222ULL ||
        ((volatile uint64_t *)grand_base)[0] != 0x3333333333333333ULL) {
        return mmap_fail("tree_isolate");
    }
    if (vmm_translate((uint64_t)(uintptr_t)parent_base, &phys) == 0 ||
        phys == 0) {
        return mmap_fail("tree_parent_pte");
    }

    serial_puts("RBOS_L2_MMAP_FORK_TREE_OK\n");

    if (mmap_space_destroy(grand) != 0 ||
        mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(parent) != 0) {
        return mmap_fail("tree_destroy");
    }

    return 0;
}

static int mmap_test_mixed_fork(void)
{
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint8_t *base;
    uint64_t phys = 0;
    uint32_t slot = 0;
    uint32_t slots_before;
    void *child_base;
    uint8_t *child_page0;
    uint8_t *child_page1;
    uint8_t *child_page2;
    uint8_t *child_page3;

    if (parent == 0 || child == 0) {
        return mmap_fail("mixed_space");
    }
    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("mixed_bind_parent");
    }

    base = (volatile uint8_t *)mmap_anon(parent, 4 * MMAP_PAGE_SIZE,
                                         MMAP_PROT_READ | MMAP_PROT_WRITE |
                                             MMAP_MAP_ANONYMOUS |
                                             MMAP_MAP_PRIVATE);
    if (base == 0) {
        return mmap_fail("mixed_map");
    }
    base[0] = 0x10;
    base[MMAP_PAGE_SIZE] = 0x11;
    base[3 * MMAP_PAGE_SIZE] = 0x13;
    if (mmap_reclaim(parent, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                     &slot) != 0) {
        return mmap_fail("mixed_reclaim");
    }
    if (mmap_unmap(parent, (void *)(uintptr_t)(base + 3 * MMAP_PAGE_SIZE),
                   MMAP_PAGE_SIZE) != 0) {
        return mmap_fail("mixed_retire");
    }

    slots_before = swap_slots_used();
    if (mmap_fork(parent, child) != 0) {
        return mmap_fail("mixed_fork");
    }
    if (swap_slots_used() != slots_before + 1U) {
        return mmap_fail("mixed_slot_copy");
    }

    child_base = mmap_area_base(child, 0);
    if (child_base == 0) {
        return mmap_fail("mixed_child_base");
    }
    child_page0 = (uint8_t *)(uintptr_t)child_base;
    child_page1 = child_page0 + MMAP_PAGE_SIZE;
    child_page2 = child_page0 + 2 * MMAP_PAGE_SIZE;
    child_page3 = child_page0 + 3 * MMAP_PAGE_SIZE;

    if (mmap_set_current_space(child) != 0) {
        return mmap_fail("mixed_bind_child");
    }
    child_page0[0] = 0x20;
    if (child_page0[0] != 0x20 || base[0] != 0x10) {
        return mmap_fail("mixed_child_present");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)child_page1,
                               MMAP_FAULT_WRITE) != 0 ||
        child_page1[0] != 0x11) {
        return mmap_fail("mixed_child_swapin");
    }
    child_page1[0] = 0x21;
    if (child_page1[0] != 0x21) {
        return mmap_fail("mixed_child_swapwrite");
    }
    child_page2[0] = 0x22;
    if (child_page2[0] != 0x22) {
        return mmap_fail("mixed_child_demand");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)child_page3,
                               MMAP_FAULT_WRITE) == 0 ||
        mmap_reclaim(child, child_page3, &slot) == 0) {
        return mmap_fail("mixed_child_retired");
    }
    if (swap_slots_used() != slots_before) {
        return mmap_fail("mixed_child_slots");
    }

    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("mixed_rebind_parent");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE),
                               MMAP_FAULT_WRITE) != 0 ||
        base[MMAP_PAGE_SIZE] != 0x11) {
        return mmap_fail("mixed_parent_swapin");
    }
    if (swap_slots_used() + 1U != slots_before || base[0] != 0x10) {
        return mmap_fail("mixed_parent_state");
    }
    if (vmm_translate((uint64_t)(uintptr_t)(base + 3 * MMAP_PAGE_SIZE),
                      &phys) != 0) {
        return mmap_fail("mixed_parent_retired");
    }

    serial_puts("RBOS_L2_MMAP_MIXED_FORK_OK\n");

    if (mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(parent) != 0) {
        return mmap_fail("mixed_destroy");
    }

    return 0;
}

static int mmap_test_swap_full_fork(void)
{
    struct mmap_space *filler = mmap_space_create();
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint8_t *filler_base;
    volatile uint8_t *parent_base;
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t area_before;
    uint32_t slot = 0;
    void *child_base;
    uint8_t *parent_page0;
    uint8_t *parent_page1;

    if (filler == 0 || parent == 0 || child == 0) {
        return mmap_fail("full_space");
    }

    filler_base = (volatile uint8_t *)mmap_anon(filler,
                                                63 * MMAP_PAGE_SIZE,
                                                MMAP_PROT_READ |
                                                    MMAP_PROT_WRITE |
                                                    MMAP_MAP_ANONYMOUS |
                                                    MMAP_MAP_PRIVATE);
    if (filler_base == 0) {
        return mmap_fail("full_filler_map");
    }
    if (mmap_set_current_space(filler) != 0) {
        return mmap_fail("full_bind_filler");
    }
    for (uint32_t page = 0; page < 63; ++page) {
        filler_base[page * MMAP_PAGE_SIZE] = (uint8_t)(page + 1U);
    }
    for (uint32_t page = 0; page < 63; ++page) {
        if (mmap_reclaim(filler,
                         (void *)(uintptr_t)(filler_base +
                                             page * MMAP_PAGE_SIZE),
                         &slot) != 0) {
            return mmap_fail("full_filler_reclaim");
        }
    }
    if (swap_slots_used() != 63U) {
        return mmap_fail("full_filler_slots");
    }

    if (mmap_set_current_space(parent) != 0) {
        return mmap_fail("full_bind_parent");
    }
    parent_base = (volatile uint8_t *)mmap_anon(parent, 2 * MMAP_PAGE_SIZE,
                                                MMAP_PROT_READ |
                                                    MMAP_PROT_WRITE |
                                                    MMAP_MAP_ANONYMOUS |
                                                    MMAP_MAP_PRIVATE);
    if (parent_base == 0) {
        return mmap_fail("full_parent_map");
    }
    parent_page0 = (uint8_t *)(uintptr_t)parent_base;
    parent_page1 = parent_page0 + MMAP_PAGE_SIZE;
    parent_page0[0] = 0x55;
    parent_page1[0] = 0x66;
    if (mmap_reclaim(parent, parent_page0, &slot) != 0) {
        return mmap_fail("full_parent_reclaim");
    }
    if (swap_slots_used() != MMAP_SWAP_SLOTS) {
        return mmap_fail("full_slots_full");
    }

    area_before = stats.areas;
    if (mmap_fork(parent, child) == 0) {
        return mmap_fail("full_fork_accept");
    }
    if (swap_slots_used() != MMAP_SWAP_SLOTS ||
        stats.areas != area_before || mmap_area_base(child, 0) != 0) {
        return mmap_fail("full_fork_rollback");
    }
    if (vmm_query_page((uint64_t)(uintptr_t)parent_page1, &phys, &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) == 0 || parent_page1[0] != 0x66) {
        return mmap_fail("full_parent_preserved");
    }
    if (vmm_translate((uint64_t)(uintptr_t)parent_page0, &phys) != 0 ||
        parent_page1[0] != 0x66) {
        return mmap_fail("full_parent_swapped");
    }

    if (mmap_space_destroy(filler) != 0) {
        return mmap_fail("full_filler_destroy");
    }
    if (swap_slots_used() != 1U) {
        return mmap_fail("full_filler_release");
    }

    if (mmap_fork(parent, child) != 0) {
        return mmap_fail("full_fork_retry");
    }
    if (mmap_set_current_space(child) != 0) {
        return mmap_fail("full_bind_child");
    }
    child_base = mmap_area_base(child, 0);
    if (child_base == 0) {
        return mmap_fail("full_child_base");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)child_base,
                               MMAP_FAULT_WRITE) != 0 ||
        ((uint8_t *)(uintptr_t)child_base)[0] != 0x55 ||
        ((uint8_t *)(uintptr_t)child_base)[MMAP_PAGE_SIZE] != 0x66) {
        return mmap_fail("full_child_data");
    }

    serial_puts("RBOS_L2_MMAP_SWAP_FULL_OK\n");

    if (mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(parent) != 0) {
        return mmap_fail("full_destroy");
    }

    return 0;
}

static int reclaim_victim_oom_test(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *base;
    uint64_t head = 0;
    uint64_t phys = 0;
    uint64_t demands;
    uint64_t reclaims;
    uint64_t areas;
    int result;

    if (space == 0) {
        return mmap_fail("oom_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("oom_bind");
    }

    base = (volatile uint8_t *)mmap_anon(space, 2 * MMAP_PAGE_SIZE,
                                         MMAP_PROT_READ | MMAP_PROT_WRITE |
                                             MMAP_MAP_ANONYMOUS |
                                             MMAP_MAP_PRIVATE);
    if (base == 0) {
        return mmap_fail("oom_map");
    }
    base[0] = 0x77;

    demands = stats.demand_faults;
    reclaims = stats.reclaims;
    areas = stats.areas;
    while (1) {
        uint64_t frame = pmm_alloc_frame();

        if (frame == 0) {
            break;
        }
        *(uint64_t *)(uintptr_t)frame = head;
        head = frame;
    }
    if (pmm_free_frames() != 0) {
        return mmap_fail("oom_reserve");
    }

    result = mmap_handle_page_fault((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE),
                                    MMAP_FAULT_WRITE);
    if (result != 0 || stats.reclaims != reclaims + 1ULL ||
        stats.demand_faults != demands + 1ULL || stats.areas != areas ||
        vmm_translate((uint64_t)(uintptr_t)base, &phys) != 0) {
        return mmap_fail("oom_reclaim");
    }

    while (head != 0) {
        uint64_t next = *(uint64_t *)(uintptr_t)head;

        (void)pmm_free_frame(head);
        head = next;
    }

    if (base[0] != 0x77 ||
        base[MMAP_PAGE_SIZE] != 0x00) {
        return mmap_fail("oom_reclaim_data");
    }
    base[MMAP_PAGE_SIZE] = 0x88;
    if (base[MMAP_PAGE_SIZE] != 0x88) {
        return mmap_fail("oom_reclaim_write");
    }

    serial_puts("RBOS_L2_MMAP_OOM_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("oom_destroy");
    }

    return 0;
}

static int mmap_test_real_oom(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *base;
    uint64_t head = 0;
    uint64_t phys = 0;
    uint64_t demands;
    uint64_t reclaims;
    int result;

    if (space == 0) {
        return mmap_fail("real_oom_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("real_oom_bind");
    }

    base = (volatile uint8_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                         MMAP_PROT_READ | MMAP_PROT_WRITE |
                                             MMAP_MAP_ANONYMOUS |
                                             MMAP_MAP_PRIVATE);
    if (base == 0) {
        return mmap_fail("real_oom_map");
    }
    demands = stats.demand_faults;
    reclaims = stats.reclaims;

    while (1) {
        uint64_t frame = pmm_alloc_frame();

        if (frame == 0) {
            break;
        }
        *(uint64_t *)(uintptr_t)frame = head;
        head = frame;
    }
    if (pmm_free_frames() != 0) {
        return mmap_fail("real_oom_reserve");
    }

    result = mmap_handle_page_fault((uint64_t)(uintptr_t)base,
                                    MMAP_FAULT_WRITE);
    if (result != MMAP_ERR_OOM || stats.demand_faults != demands ||
        stats.reclaims != reclaims ||
        vmm_translate((uint64_t)(uintptr_t)base, &phys) != 0) {
        return mmap_fail("real_oom_rollback");
    }

    while (head != 0) {
        uint64_t next = *(uint64_t *)(uintptr_t)head;

        (void)pmm_free_frame(head);
        head = next;
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)base,
                               MMAP_FAULT_WRITE) != 0) {
        return mmap_fail("real_oom_retry");
    }
    base[0] = 0x99;
    if (base[0] != 0x99) {
        return mmap_fail("real_oom_data");
    }

    serial_puts("RBOS_L2_MMAP_REAL_OOM_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return mmap_fail("real_oom_destroy");
    }

    return reclaim_victim_oom_test();
}

static int mmap_test_public_api(void)
{
    struct mmap_space *space = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    struct mmap_space *doomed = mmap_space_create();
    void *first;
    void *second;
    void *swapped;
    void *retired;
    void *unaligned;
    uint64_t phys = 0;
    uint64_t area_count;
    uint32_t slot = 0;

    if (space == 0 || child == 0 || doomed == 0) {
        return mmap_fail("api_space");
    }

    if (mmap_unmap(0, (void *)(uintptr_t)MMAP_PAGE_SIZE,
                   MMAP_PAGE_SIZE) == 0 ||
        mmap_unmap(space, 0, MMAP_PAGE_SIZE) == 0 ||
        mmap_reclaim(0, (void *)(uintptr_t)MMAP_PAGE_SIZE, &slot) == 0 ||
        mmap_fork(0, child) == 0 || mmap_fork(space, 0) == 0 ||
        mmap_space_destroy(0) == 0) {
        return mmap_fail("api_null");
    }

    first = mmap_anon(space, 2 * MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE |
                          MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    second = mmap_anon(space, MMAP_PAGE_SIZE,
                       MMAP_PROT_READ | MMAP_PROT_WRITE |
                           MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (first == 0 || second == 0 ||
        second != (void *)(uintptr_t)((uint8_t *)first + 2 * MMAP_PAGE_SIZE)) {
        return mmap_fail("api_adjacent");
    }
    if (mmap_set_current_space(space) != 0) {
        return mmap_fail("api_bind");
    }
    ((volatile uint8_t *)first)[0] = 0x01;
    ((volatile uint8_t *)first)[MMAP_PAGE_SIZE] = 0x02;
    ((volatile uint8_t *)second)[0] = 0x03;
    if (mmap_unmap(space, first, (size_t)-1) == 0 ||
        mmap_unmap(space, (void *)(uintptr_t)MMAP_VIRTUAL_LIMIT,
                   MMAP_PAGE_SIZE) == 0) {
        return mmap_fail("api_length");
    }
    area_count = stats.areas;
    if (mmap_unmap(space, first, 3 * MMAP_PAGE_SIZE) != 0 ||
        stats.areas + 2ULL != area_count) {
        return mmap_fail("api_span");
    }
    if (vmm_translate((uint64_t)(uintptr_t)first, &phys) != 0 ||
        vmm_translate((uint64_t)(uintptr_t)second, &phys) != 0) {
        return mmap_fail("api_span_live");
    }

    swapped = mmap_anon(space, MMAP_PAGE_SIZE,
                        MMAP_PROT_READ | MMAP_PROT_WRITE |
                            MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (swapped == 0) {
        return mmap_fail("api_swap_map");
    }
    ((volatile uint8_t *)swapped)[0] = 0x04;
    if (mmap_reclaim(space, swapped, &slot) != 0 ||
        mmap_reclaim(space, swapped, &slot) == 0) {
        return mmap_fail("api_double_reclaim");
    }

    retired = mmap_anon(space, 2 * MMAP_PAGE_SIZE,
                        MMAP_PROT_READ | MMAP_PROT_WRITE |
                            MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    unaligned = mmap_anon(space, MMAP_PAGE_SIZE,
                          MMAP_PROT_READ | MMAP_PROT_WRITE |
                              MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (retired == 0 || unaligned == 0) {
        return mmap_fail("api_retired_map");
    }
    ((volatile uint8_t *)retired)[0] = 0x05;
    ((volatile uint8_t *)unaligned)[0] = 0x06;
    if (mmap_unmap(space, retired, MMAP_PAGE_SIZE) != 0 ||
        mmap_reclaim(space, retired, &slot) == 0 ||
        mmap_reclaim(space,
                     (void *)(uintptr_t)((uint8_t *)unaligned + 1), &slot) ==
            0) {
        return mmap_fail("api_reclaim_states");
    }

    area_count = stats.areas;
    if (mmap_area_base(space, MMAP_MAX_AREAS) != 0 ||
        mmap_area_base(space, MMAP_MAX_AREAS - 1U) != 0) {
        return mmap_fail("api_area_base");
    }
    if (mmap_space_destroy(doomed) != 0 ||
        mmap_space_destroy(doomed) == 0 ||
        mmap_set_current_space(doomed) == 0) {
        return mmap_fail("api_destroyed");
    }
    if (stats.areas != area_count) {
        return mmap_fail("api_stats");
    }

    serial_puts("RBOS_L2_MMAP_API_OK\n");

    if (mmap_space_destroy(child) != 0 ||
        mmap_space_destroy(space) != 0) {
        return mmap_fail("api_destroy");
    }

    return 0;
}

static uint64_t mmap_live_pages(void)
{
    uint64_t count = 0;

    for (uint32_t space_index = 0; space_index < MMAP_MAX_SPACES;
         ++space_index) {
        const struct mmap_space *space = &spaces[space_index];

        if (space->used == 0) {
            continue;
        }

        for (uint32_t area_index = 0; area_index < MMAP_MAX_AREAS;
             ++area_index) {
            const struct mmap_area *area = &space->areas[area_index];

            if (area->used == 0) {
                continue;
            }

            for (uint32_t page_index = 0; page_index < area->page_count;
                 ++page_index) {
                uint8_t state = area->pages[page_index].state;

                if (state == MMAP_PAGE_PRESENT ||
                    state == MMAP_PAGE_SWAPPED) {
                    count++;
                }
            }
        }
    }

    return count;
}

static int mmap_test_invariants(void)
{
    for (uint32_t index = 0; index < MMAP_COW_SLOTS; ++index) {
        if (cow_table[index].used != 0) {
            return mmap_fail("invariant_cow");
        }
    }
    if (stats.spaces != 0 || stats.areas != 0) {
        return mmap_fail("invariant_spaces");
    }
    if (swap_slots_used() != 0) {
        return mmap_fail("invariant_swap");
    }
    if (mmap_live_pages() != 0) {
        return mmap_fail("invariant_pages");
    }

    serial_puts("RBOS_L2_MMAP_INVARIANTS_OK\n");
    return 0;
}

int mmap_selftest(void)
{
    if (mmap_ready == 0 && mmap_init() != 0) {
        return mmap_fail("init");
    }

    if (mmap_test_demand() != 0) {
        return -1;
    }
    if (mmap_test_ring3() != 0) {
        return -1;
    }
    if (mmap_test_cow() != 0) {
        return -1;
    }
    if (mmap_test_swap() != 0) {
        return -1;
    }
    if (mmap_test_unmap() != 0) {
        return -1;
    }
    if (mmap_test_edges() != 0) {
        return -1;
    }
    if (mmap_test_exhaustion() != 0) {
        return -1;
    }
    if (mmap_test_recovery() != 0) {
        return -1;
    }
    if (mmap_test_capacity() != 0) {
        return -1;
    }
    if (mmap_test_resource() != 0) {
        return -1;
    }
    if (mmap_test_protection() != 0) {
        return -1;
    }
    if (mmap_test_inject() != 0) {
        return -1;
    }
    if (mmap_test_lifecycle() != 0) {
        return -1;
    }
    if (mmap_test_binding() != 0) {
        return -1;
    }
    if (mmap_test_user_faults() != 0) {
        return -1;
    }
    if (mmap_test_malformed_faults() != 0) {
        return -1;
    }
    if (mmap_test_fork_children() != 0) {
        return -1;
    }
    if (mmap_test_mixed_fork() != 0) {
        return -1;
    }
    if (mmap_test_swap_full_fork() != 0) {
        return -1;
    }
    if (mmap_test_real_oom() != 0) {
        return -1;
    }
    if (mmap_test_public_api() != 0) {
        return -1;
    }
    if (mmap_test_invariants() != 0) {
        return -1;
    }

    serial_puts("RBOS_L2_MMAP_SELFTEST_OK DEMAND=");
    serial_write_hex(stats.demand_faults);
    serial_puts(" COW=");
    serial_write_hex(stats.cow_faults);
    serial_puts(" RECLAIM=");
    serial_write_hex(stats.reclaims);
    serial_puts(" SWAPIN=");
    serial_write_hex(stats.swapins);
    serial_puts("\n");

    return 0;
}
