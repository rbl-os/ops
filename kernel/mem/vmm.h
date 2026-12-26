#ifndef RBOS_MEM_VMM_H
#define RBOS_MEM_VMM_H

#include <stdint.h>

#define VMM_PAGE_SIZE 4096ULL
#define VMM_VIRTUAL_BASE 0x0000008000000000ULL
#define VMM_IDENTITY_GIB 4ULL
#define VMM_IDENTITY_LIMIT (VMM_IDENTITY_GIB << 30)

#define VMM_FLAG_WRITABLE (1ULL << 1)
#define VMM_FLAG_USER (1ULL << 2)
#define VMM_FLAG_PWT (1ULL << 3)
#define VMM_FLAG_PCD (1ULL << 4)
#define VMM_FLAG_NX (1ULL << 63)

int vmm_init(void);
int vmm_nx_supported(void);
int vmm_identity_range(uint64_t address, uint64_t length);
int vmm_map_page(uint64_t virt, uint64_t phys, uint64_t flags);
int vmm_unmap_page(uint64_t virt);
int vmm_remap_page(uint64_t virt, uint64_t phys, uint64_t flags);
int vmm_protect_page(uint64_t virt, uint64_t flags);
int vmm_translate(uint64_t virt, uint64_t *phys_out);
int vmm_query_page(uint64_t virt, uint64_t *phys_out, uint64_t *flags_out);
void vmm_invlpg(uint64_t virt);
uint64_t vmm_kernel_pml4_phys(void);

#endif
