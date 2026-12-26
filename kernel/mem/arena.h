#ifndef RBOS_MEM_ARENA_H
#define RBOS_MEM_ARENA_H

#include <stdint.h>
#include <stddef.h>

#define FIBER_ARENA_MAX 16
#define FIBER_ARENA_ALIGNMENT 16

struct fiber_arena {
    uint32_t fiber_id;
    int active;
    uintptr_t base;
    size_t size;
    size_t used;
    size_t peak;
    uint32_t allocations;
    uint32_t resets;
    size_t alignment;
};

struct fiber_arena *fiber_arena_create(uint32_t fiber_id, size_t size);
struct fiber_arena *fiber_arena_lookup(uint32_t fiber_id);
void *fiber_arena_alloc(uint32_t fiber_id, size_t size);
void *fiber_arena_alloc_aligned(uint32_t fiber_id, size_t size, size_t alignment);
int fiber_arena_reset(uint32_t fiber_id);
size_t fiber_arena_free_space(const struct fiber_arena *arena);
size_t fiber_arena_used(const struct fiber_arena *arena);
size_t fiber_arena_peak(const struct fiber_arena *arena);

#endif
