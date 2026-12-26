#ifndef RBOS_MEM_MEMMAP_H
#define RBOS_MEM_MEMMAP_H

#include <stdint.h>

#define MEMMAP_MAX_REGIONS 64
#define MEMMAP_MAX_RESERVED 32

struct mem_range {
    uint64_t base;
    uint64_t end;
};

struct memmap_info {
    uint32_t available_count;
    uint32_t reserved_count;
    uint64_t total_available;
    uint64_t highest_address;
    struct mem_range available[MEMMAP_MAX_REGIONS];
    struct mem_range reserved[MEMMAP_MAX_RESERVED];
};

int memmap_parse(uint32_t magic, uintptr_t info);
const struct memmap_info *memmap_get(void);

#endif
