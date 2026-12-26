#include "arena.h"
#include "heap.h"

static struct fiber_arena arenas[FIBER_ARENA_MAX];

struct fiber_arena *fiber_arena_lookup(uint32_t fiber_id)
{
    for (uint32_t index = 0; index < FIBER_ARENA_MAX; ++index) {
        if (arenas[index].active != 0 && arenas[index].fiber_id == fiber_id) {
            return &arenas[index];
        }
    }

    return 0;
}

struct fiber_arena *fiber_arena_create(uint32_t fiber_id, size_t size)
{
    struct fiber_arena *existing = fiber_arena_lookup(fiber_id);

    if (existing != 0) {
        return existing;
    }
    if (size == 0) {
        return 0;
    }

    struct fiber_arena *arena = 0;
    for (uint32_t index = 0; index < FIBER_ARENA_MAX; ++index) {
        if (arenas[index].active == 0) {
            arena = &arenas[index];
            break;
        }
    }

    if (arena == 0) {
        return 0;
    }

    void *base = kmalloc_aligned(size, FIBER_ARENA_ALIGNMENT);
    if (base == 0) {
        return 0;
    }

    arena->fiber_id = fiber_id;
    arena->active = 1;
    arena->base = (uintptr_t)base;
    arena->size = size;
    arena->used = 0;
    arena->peak = 0;
    arena->allocations = 0;
    arena->resets = 0;
    arena->alignment = FIBER_ARENA_ALIGNMENT;

    return arena;
}

void *fiber_arena_alloc_aligned(uint32_t fiber_id, size_t size, size_t alignment)
{
    struct fiber_arena *arena = fiber_arena_lookup(fiber_id);

    if (arena == 0) {
        return 0;
    }
    if (alignment < 1) {
        alignment = 1;
    }
    if ((alignment & (alignment - 1)) != 0) {
        return 0;
    }

    uintptr_t mask = (uintptr_t)(alignment - 1);
    uintptr_t start = (arena->base + arena->used + mask) & ~mask;

    if (start < arena->base) {
        return 0;
    }

    size_t offset = (size_t)(start - arena->base);
    if (offset > arena->size) {
        return 0;
    }
    if (size > arena->size - offset) {
        return 0;
    }

    arena->used = offset + size;
    if (arena->used > arena->peak) {
        arena->peak = arena->used;
    }
    arena->allocations++;

    return (void *)start;
}

void *fiber_arena_alloc(uint32_t fiber_id, size_t size)
{
    struct fiber_arena *arena = fiber_arena_lookup(fiber_id);

    if (arena == 0) {
        return 0;
    }

    return fiber_arena_alloc_aligned(fiber_id, size, arena->alignment);
}

int fiber_arena_reset(uint32_t fiber_id)
{
    struct fiber_arena *arena = fiber_arena_lookup(fiber_id);

    if (arena == 0) {
        return -1;
    }

    arena->used = 0;
    arena->resets++;

    return 0;
}

size_t fiber_arena_free_space(const struct fiber_arena *arena)
{
    if (arena == 0 || arena->active == 0) {
        return 0;
    }

    return arena->size - arena->used;
}

size_t fiber_arena_used(const struct fiber_arena *arena)
{
    if (arena == 0 || arena->active == 0) {
        return 0;
    }

    return arena->used;
}

size_t fiber_arena_peak(const struct fiber_arena *arena)
{
    if (arena == 0 || arena->active == 0) {
        return 0;
    }

    return arena->peak;
}
