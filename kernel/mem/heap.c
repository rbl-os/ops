#include "heap.h"
#include "pmm.h"
#include "memutil.h"

#define HEAP_ALIGNMENT 16u
#define HEAP_HEADER_SIZE 32u
#define HEAP_MAGIC 0x5242485054455354ULL

struct heap_header {
    uint64_t magic;
    uint64_t total;
    uint64_t size;
    uint64_t align;
};

struct heap_free {
    size_t size;
    struct heap_free *next;
};

static uintptr_t heap_base;
static size_t heap_size;
static size_t heap_bump;
static size_t heap_live;
static size_t heap_peak;
static struct heap_free *free_head;
static int heap_ready;
static int heap_fail_active;
static size_t heap_fail_countdown;

void heap_test_fail_after(size_t successful_allocations)
{
    heap_fail_active = 1;
    heap_fail_countdown = successful_allocations;
}

void heap_test_fail_clear(void)
{
    heap_fail_active = 0;
    heap_fail_countdown = 0;
}

static uintptr_t align_up_ptr(uintptr_t value, size_t alignment)
{
    return (value + (uintptr_t)(alignment - 1u)) &
           ~(uintptr_t)(alignment - 1u);
}

static size_t align_up_size(size_t value, size_t alignment)
{
    return (value + (alignment - 1u)) & ~(alignment - 1u);
}

static void heap_free_insert(uintptr_t start, size_t length)
{
    struct heap_free *previous = 0;
    struct heap_free *cursor = free_head;
    struct heap_free *node;

    if (length < sizeof(struct heap_free)) {
        return;
    }

    while (cursor != 0 && (uintptr_t)cursor < start) {
        previous = cursor;
        cursor = cursor->next;
    }

    if (previous != 0 &&
        (uintptr_t)previous + previous->size == start) {
        previous->size += length;
        if (cursor != 0 &&
            (uintptr_t)previous + previous->size == (uintptr_t)cursor) {
            previous->size += cursor->size;
            previous->next = cursor->next;
        }
        return;
    }

    node = (struct heap_free *)start;
    node->size = length;
    node->next = cursor;
    if (previous != 0) {
        previous->next = node;
    } else {
        free_head = node;
    }

    if (cursor != 0 && start + length == (uintptr_t)cursor) {
        node->size += cursor->size;
        node->next = cursor->next;
    }
}

int heap_init(size_t bytes)
{
    if (bytes == 0) {
        return -1;
    }

    size_t frames = (bytes + PMM_PAGE_SIZE - 1ULL) / PMM_PAGE_SIZE;
    uint64_t phys = 0;

    if (pmm_alloc_contiguous(frames, &phys) != 0) {
        return -1;
    }

    heap_base = (uintptr_t)phys;
    heap_size = frames * PMM_PAGE_SIZE;
    heap_bump = 0;
    heap_live = 0;
    heap_peak = 0;
    free_head = 0;
    heap_ready = 1;

    return 0;
}

void *kmalloc_aligned(size_t size, size_t alignment)
{
    size_t requested_alignment;
    size_t span;
    struct heap_free **link;

    if (heap_ready == 0 || size > heap_size) {
        return 0;
    }
    if (heap_fail_active != 0) {
        if (heap_fail_countdown == 0) {
            return 0;
        }
        heap_fail_countdown--;
    }
    if (alignment == 0) {
        alignment = 1;
    }
    if ((alignment & (alignment - 1u)) != 0) {
        return 0;
    }

    requested_alignment =
        alignment < HEAP_ALIGNMENT ? HEAP_ALIGNMENT : alignment;
    if (HEAP_HEADER_SIZE + size < HEAP_HEADER_SIZE) {
        return 0;
    }
    span = align_up_size(HEAP_HEADER_SIZE + size, HEAP_ALIGNMENT);
    if (span < HEAP_HEADER_SIZE + size || span > heap_size) {
        return 0;
    }

    link = &free_head;
    while (*link != 0) {
        struct heap_free *node = *link;
        uintptr_t start = (uintptr_t)node;
        size_t available = node->size;
        uintptr_t end = start + available;
        uintptr_t user;
        uintptr_t header_address;
        uintptr_t allocated_end;
        struct heap_header *header;

        if (requested_alignment <= HEAP_ALIGNMENT) {
            user = start + HEAP_HEADER_SIZE;
        } else {
            user = align_up_ptr(start + HEAP_HEADER_SIZE,
                                requested_alignment);
        }
        if (user < start + HEAP_HEADER_SIZE || user > end ||
            size > (size_t)(end - user)) {
            link = &node->next;
            continue;
        }

        header_address = user - HEAP_HEADER_SIZE;
        allocated_end = header_address + span;
        if (allocated_end > end) {
            link = &node->next;
            continue;
        }

        *link = node->next;
        if (header_address > start) {
            heap_free_insert(start, (size_t)(header_address - start));
        }
        if (end > allocated_end) {
            heap_free_insert(allocated_end, (size_t)(end - allocated_end));
        }

        header = (struct heap_header *)header_address;
        header->magic = HEAP_MAGIC;
        header->total = span;
        header->size = size;
        header->align = requested_alignment;

        heap_live += size;
        if (heap_live > heap_peak) {
            heap_peak = heap_live;
        }
        return (void *)user;
    }

    {
        uintptr_t top = heap_base + heap_bump;
        uintptr_t header_address = align_up_ptr(top, HEAP_ALIGNMENT);
        uintptr_t user;
        uintptr_t end;
        struct heap_header *header;

        if (requested_alignment > HEAP_ALIGNMENT) {
            user = align_up_ptr(header_address + HEAP_HEADER_SIZE,
                                requested_alignment);
            header_address = user - HEAP_HEADER_SIZE;
        }
        user = header_address + HEAP_HEADER_SIZE;
        if (header_address < top ||
            header_address > heap_base + heap_size ||
            span > (size_t)((heap_base + heap_size) - header_address)) {
            return 0;
        }

        end = header_address + span;
        heap_bump = (size_t)(end - heap_base);

        header = (struct heap_header *)header_address;
        header->magic = HEAP_MAGIC;
        header->total = span;
        header->size = size;
        header->align = requested_alignment;

        heap_live += size;
        if (heap_live > heap_peak) {
            heap_peak = heap_live;
        }
        return (void *)user;
    }
}

void *kmalloc(size_t size)
{
    return kmalloc_aligned(size, HEAP_ALIGNMENT);
}

void *kzalloc(size_t size)
{
    void *memory = kmalloc(size);

    if (memory != 0) {
        memset(memory, 0, size);
    }

    return memory;
}

void kfree(void *memory)
{
    uintptr_t user;
    struct heap_header *header;

    if (heap_ready == 0 || memory == 0) {
        return;
    }

    user = (uintptr_t)memory;
    if (user < heap_base + HEAP_HEADER_SIZE || user >= heap_base + heap_size) {
        return;
    }

    header = (struct heap_header *)(user - HEAP_HEADER_SIZE);
    if (header->magic != HEAP_MAGIC) {
        return;
    }
    if (header->total < HEAP_HEADER_SIZE ||
        header->total > heap_size) {
        return;
    }

    if (header->size <= heap_live) {
        heap_live -= (size_t)header->size;
    } else {
        heap_live = 0;
    }
    header->magic = 0;
    heap_free_insert((uintptr_t)header, (size_t)header->total);
}

int heap_pointer_valid(const void *memory, size_t minimum_size)
{
    uintptr_t user;
    const struct heap_header *header;

    if (heap_ready == 0 || memory == 0) {
        return 0;
    }
    user = (uintptr_t)memory;
    if (user < heap_base + HEAP_HEADER_SIZE ||
        user >= heap_base + heap_size) {
        return 0;
    }
    if ((user & (HEAP_ALIGNMENT - 1u)) != 0) {
        return 0;
    }
    header = (const struct heap_header *)(user - HEAP_HEADER_SIZE);
    if (header->magic != HEAP_MAGIC ||
        header->total < HEAP_HEADER_SIZE || header->total > heap_size ||
        header->size < minimum_size || header->size > heap_size ||
        header->align < HEAP_ALIGNMENT || header->align > heap_size ||
        (header->align & (header->align - 1u)) != 0) {
        return 0;
    }
    return 1;
}

int heap_pointer_valid_exact(const void *memory, size_t expected_size)
{
    const struct heap_header *header;

    if (expected_size == 0 ||
        heap_pointer_valid(memory, expected_size) == 0) {
        return 0;
    }
    header = (const struct heap_header *)
        ((uintptr_t)memory - HEAP_HEADER_SIZE);
    return header->size == expected_size ? 1 : 0;
}

size_t heap_free_space(void)
{
    size_t total;
    struct heap_free *cursor;

    if (heap_ready == 0) {
        return 0;
    }

    total = heap_bump <= heap_size ? heap_size - heap_bump : 0;
    cursor = free_head;
    while (cursor != 0) {
        total += cursor->size;
        cursor = cursor->next;
    }

    return total;
}

size_t heap_used_bytes(void)
{
    if (heap_ready == 0) {
        return 0;
    }

    return heap_live;
}

size_t heap_peak_bytes(void)
{
    if (heap_ready == 0) {
        return 0;
    }

    return heap_peak;
}
