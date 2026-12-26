#ifndef RBOS_MEM_PMM_H
#define RBOS_MEM_PMM_H

#include <stdint.h>
#include <stddef.h>

#define PMM_PAGE_SIZE 4096ULL
#define PMM_MAX_PHYSICAL 0x100000000ULL

struct pmm_stats {
    uint64_t total_frames;
    uint64_t free_frames;
    uint64_t used_frames;
    uint64_t managed_bytes;
    uint32_t available_regions;
};

int pmm_init(void);
uint64_t pmm_alloc_frame(void);
int pmm_alloc_contiguous(size_t count, uint64_t *out_phys);
int pmm_free_frame(uint64_t phys);
int pmm_frame_is_used(uint64_t phys);
uint64_t pmm_total_frames(void);
uint64_t pmm_free_frames(void);
uint64_t pmm_used_frames(void);
const struct pmm_stats *pmm_get_stats(void);

#endif
