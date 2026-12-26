#include "vmm.h"
#include "pmm.h"
#include "memutil.h"

#define PTE_PRESENT (1ULL << 0)
#define PTE_WRITABLE (1ULL << 1)
#define PTE_USER (1ULL << 2)
#define PTE_HUGE (1ULL << 7)
#define PTE_ADDR_4K 0x000FFFFFFFFFF000ULL
#define PTE_ADDR_2M 0x000FFFFFFFE00000ULL
#define PTE_ADDR_1G 0x000FFFFFC0000000ULL

#define IDENTITY_GIB VMM_IDENTITY_GIB

static uint64_t kernel_pml4[512] __attribute__((aligned(4096)));
static uint64_t kernel_pdpt[512] __attribute__((aligned(4096)));
static uint64_t kernel_pd[IDENTITY_GIB][512] __attribute__((aligned(4096)));
static int nx_supported;

static int detect_nx_support(void)
{
    uint32_t eax;
    uint32_t ebx;
    uint32_t ecx;
    uint32_t edx;

    __asm__ volatile("cpuid"
                     : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx)
                     : "a"(0x80000000U), "c"(0));
    if (eax < 0x80000001U) {
        return 0;
    }

    __asm__ volatile("cpuid"
                     : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx)
                     : "a"(0x80000001U), "c"(0));
    return (edx & (1U << 20)) != 0;
}

static inline void write_cr3(uint64_t value)
{
    __asm__ volatile("mov %0, %%cr3" : : "r"(value) : "memory");
}

static void enable_write_protect(void)
{
    uint64_t cr0;

    __asm__ volatile("mov %%cr0, %0" : "=r"(cr0) : : "memory");
    cr0 |= (1ULL << 16);
    __asm__ volatile("mov %0, %%cr0" : : "r"(cr0) : "memory");
}

static uint64_t table_alloc(void)
{
    uint64_t phys = pmm_alloc_frame();

    if (phys == 0) {
        return 0;
    }

    memset((void *)(uintptr_t)phys, 0, VMM_PAGE_SIZE);
    return phys;
}

int vmm_init(void)
{
    for (uint32_t index = 0; index < 512; ++index) {
        kernel_pml4[index] = 0;
        kernel_pdpt[index] = 0;
    }

    for (uint64_t gigabyte = 0; gigabyte < IDENTITY_GIB; ++gigabyte) {
        uint64_t pd_phys = (uint64_t)(uintptr_t)kernel_pd[gigabyte];

        kernel_pdpt[gigabyte] = pd_phys | PTE_PRESENT | PTE_WRITABLE;

        for (uint64_t entry = 0; entry < 512; ++entry) {
            uint64_t phys = (gigabyte << 30) | (entry << 21);
            kernel_pd[gigabyte][entry] = phys | PTE_PRESENT | PTE_WRITABLE | PTE_HUGE;
        }
    }

    kernel_pml4[0] = ((uint64_t)(uintptr_t)kernel_pdpt) | PTE_PRESENT | PTE_WRITABLE;
    nx_supported = detect_nx_support();

    write_cr3((uint64_t)(uintptr_t)kernel_pml4);
    enable_write_protect();
    return 0;
}

int vmm_nx_supported(void)
{
    return nx_supported;
}

static uint64_t *next_table(uint64_t *entry, uint64_t flags)
{
    if ((*entry & PTE_PRESENT) == 0) {
        uint64_t phys = table_alloc();

        if (phys == 0) {
            return 0;
        }

        *entry = phys | PTE_PRESENT | PTE_WRITABLE | (flags & PTE_USER);
    } else {
        if ((*entry & PTE_HUGE) != 0) {
            return 0;
        }
        *entry |= (flags & (PTE_WRITABLE | PTE_USER));
    }

    return (uint64_t *)(uintptr_t)(*entry & PTE_ADDR_4K);
}

int vmm_map_page(uint64_t virt, uint64_t phys, uint64_t flags)
{
    if ((virt % VMM_PAGE_SIZE) != 0 || (phys % VMM_PAGE_SIZE) != 0) {
        return -1;
    }

    uint64_t pml4_index = (virt >> 39) & 0x1FFULL;
    uint64_t pdpt_index = (virt >> 30) & 0x1FFULL;
    uint64_t pd_index = (virt >> 21) & 0x1FFULL;
    uint64_t pt_index = (virt >> 12) & 0x1FFULL;

    uint64_t *pdpt = next_table(&kernel_pml4[pml4_index], flags);
    if (pdpt == 0) {
        return -2;
    }

    uint64_t *pd = next_table(&pdpt[pdpt_index], flags);
    if (pd == 0) {
        return -3;
    }

    uint64_t *pt = next_table(&pd[pd_index], flags);
    if (pt == 0) {
        return -4;
    }

    if ((pt[pt_index] & PTE_PRESENT) != 0) {
        return -5;
    }

    pt[pt_index] = (phys & PTE_ADDR_4K) | PTE_PRESENT |
                   (flags & (PTE_WRITABLE | PTE_USER | VMM_FLAG_PWT |
                             VMM_FLAG_PCD | VMM_FLAG_NX));
    vmm_invlpg(virt);

    return 0;
}

int vmm_unmap_page(uint64_t virt)
{
    if ((virt % VMM_PAGE_SIZE) != 0) {
        return -1;
    }

    uint64_t pml4_index = (virt >> 39) & 0x1FFULL;
    uint64_t pdpt_index = (virt >> 30) & 0x1FFULL;
    uint64_t pd_index = (virt >> 21) & 0x1FFULL;
    uint64_t pt_index = (virt >> 12) & 0x1FFULL;

    uint64_t pml4_entry = kernel_pml4[pml4_index];
    if ((pml4_entry & PTE_PRESENT) == 0) {
        return -1;
    }

    uint64_t *pdpt = (uint64_t *)(uintptr_t)(pml4_entry & PTE_ADDR_4K);
    uint64_t pdpt_entry = pdpt[pdpt_index];
    if ((pdpt_entry & PTE_PRESENT) == 0 || (pdpt_entry & PTE_HUGE) != 0) {
        return -1;
    }

    uint64_t *pd = (uint64_t *)(uintptr_t)(pdpt_entry & PTE_ADDR_4K);
    uint64_t pd_entry = pd[pd_index];
    if ((pd_entry & PTE_PRESENT) == 0 || (pd_entry & PTE_HUGE) != 0) {
        return -1;
    }

    uint64_t *pt = (uint64_t *)(uintptr_t)(pd_entry & PTE_ADDR_4K);
    if ((pt[pt_index] & PTE_PRESENT) == 0) {
        return -1;
    }

    pt[pt_index] = 0;
    vmm_invlpg(virt);
    return 0;
}

int vmm_remap_page(uint64_t virt, uint64_t phys, uint64_t flags)
{
    if ((virt % VMM_PAGE_SIZE) != 0 || (phys % VMM_PAGE_SIZE) != 0) {
        return -1;
    }

    uint64_t pml4_index = (virt >> 39) & 0x1FFULL;
    uint64_t pdpt_index = (virt >> 30) & 0x1FFULL;
    uint64_t pd_index = (virt >> 21) & 0x1FFULL;
    uint64_t pt_index = (virt >> 12) & 0x1FFULL;

    uint64_t pml4_entry = kernel_pml4[pml4_index];
    if ((pml4_entry & PTE_PRESENT) == 0) {
        return -1;
    }

    uint64_t *pdpt = (uint64_t *)(uintptr_t)(pml4_entry & PTE_ADDR_4K);
    uint64_t pdpt_entry = pdpt[pdpt_index];
    if ((pdpt_entry & PTE_PRESENT) == 0 || (pdpt_entry & PTE_HUGE) != 0) {
        return -1;
    }

    uint64_t *pd = (uint64_t *)(uintptr_t)(pdpt_entry & PTE_ADDR_4K);
    uint64_t pd_entry = pd[pd_index];
    if ((pd_entry & PTE_PRESENT) == 0 || (pd_entry & PTE_HUGE) != 0) {
        return -1;
    }

    uint64_t *pt = (uint64_t *)(uintptr_t)(pd_entry & PTE_ADDR_4K);
    if ((pt[pt_index] & PTE_PRESENT) == 0) {
        return -1;
    }

    pt[pt_index] = (phys & PTE_ADDR_4K) | PTE_PRESENT |
                   (flags & (PTE_WRITABLE | PTE_USER | VMM_FLAG_PWT |
                             VMM_FLAG_PCD | VMM_FLAG_NX));
    vmm_invlpg(virt);
    return 0;
}

int vmm_protect_page(uint64_t virt, uint64_t flags)
{
    if ((virt % VMM_PAGE_SIZE) != 0) {
        return -1;
    }

    uint64_t pml4_index = (virt >> 39) & 0x1FFULL;
    uint64_t pdpt_index = (virt >> 30) & 0x1FFULL;
    uint64_t pd_index = (virt >> 21) & 0x1FFULL;
    uint64_t pt_index = (virt >> 12) & 0x1FFULL;

    uint64_t pml4_entry = kernel_pml4[pml4_index];
    if ((pml4_entry & PTE_PRESENT) == 0) {
        return -1;
    }

    uint64_t *pdpt = (uint64_t *)(uintptr_t)(pml4_entry & PTE_ADDR_4K);
    uint64_t pdpt_entry = pdpt[pdpt_index];
    if ((pdpt_entry & PTE_PRESENT) == 0 || (pdpt_entry & PTE_HUGE) != 0) {
        return -1;
    }

    uint64_t *pd = (uint64_t *)(uintptr_t)(pdpt_entry & PTE_ADDR_4K);
    uint64_t pd_entry = pd[pd_index];
    if ((pd_entry & PTE_PRESENT) == 0 || (pd_entry & PTE_HUGE) != 0) {
        return -1;
    }

    uint64_t *pt = (uint64_t *)(uintptr_t)(pd_entry & PTE_ADDR_4K);
    uint64_t pt_entry = pt[pt_index];
    if ((pt_entry & PTE_PRESENT) == 0) {
        return -1;
    }

    pt[pt_index] = (pt_entry & PTE_ADDR_4K) | PTE_PRESENT |
                   (flags & (PTE_WRITABLE | PTE_USER | VMM_FLAG_PWT |
                             VMM_FLAG_PCD | VMM_FLAG_NX));
    vmm_invlpg(virt);
    return 0;
}

int vmm_query_page(uint64_t virt, uint64_t *phys_out, uint64_t *flags_out)
{
    uint64_t pml4_index = (virt >> 39) & 0x1FFULL;
    uint64_t pdpt_index = (virt >> 30) & 0x1FFULL;
    uint64_t pd_index = (virt >> 21) & 0x1FFULL;
    uint64_t pt_index = (virt >> 12) & 0x1FFULL;

    uint64_t pml4_entry = kernel_pml4[pml4_index];
    if ((pml4_entry & PTE_PRESENT) == 0) {
        return 0;
    }

    uint64_t *pdpt = (uint64_t *)(uintptr_t)(pml4_entry & PTE_ADDR_4K);
    uint64_t pdpt_entry = pdpt[pdpt_index];
    if ((pdpt_entry & PTE_PRESENT) == 0 || (pdpt_entry & PTE_HUGE) != 0) {
        return 0;
    }

    uint64_t *pd = (uint64_t *)(uintptr_t)(pdpt_entry & PTE_ADDR_4K);
    uint64_t pd_entry = pd[pd_index];
    if ((pd_entry & PTE_PRESENT) == 0 || (pd_entry & PTE_HUGE) != 0) {
        return 0;
    }

    uint64_t *pt = (uint64_t *)(uintptr_t)(pd_entry & PTE_ADDR_4K);
    uint64_t pt_entry = pt[pt_index];
    if ((pt_entry & PTE_PRESENT) == 0) {
        return 0;
    }

    if (phys_out != 0) {
        *phys_out = (pt_entry & PTE_ADDR_4K) | (virt & 0xFFFULL);
    }
    if (flags_out != 0) {
        *flags_out = pt_entry & (PTE_WRITABLE | PTE_USER | VMM_FLAG_PWT |
                                 VMM_FLAG_PCD | VMM_FLAG_NX);
    }
    return 1;
}

int vmm_translate(uint64_t virt, uint64_t *phys_out)
{
    if (phys_out == 0) {
        return 0;
    }

    uint64_t pml4_index = (virt >> 39) & 0x1FFULL;
    uint64_t pdpt_index = (virt >> 30) & 0x1FFULL;
    uint64_t pd_index = (virt >> 21) & 0x1FFULL;
    uint64_t pt_index = (virt >> 12) & 0x1FFULL;

    uint64_t pml4_entry = kernel_pml4[pml4_index];
    if ((pml4_entry & PTE_PRESENT) == 0) {
        return 0;
    }

    uint64_t *pdpt = (uint64_t *)(uintptr_t)(pml4_entry & PTE_ADDR_4K);
    uint64_t pdpt_entry = pdpt[pdpt_index];
    if ((pdpt_entry & PTE_PRESENT) == 0) {
        return 0;
    }
    if ((pdpt_entry & PTE_HUGE) != 0) {
        *phys_out = (pdpt_entry & PTE_ADDR_1G) | (virt & 0x3FFFFFFFULL);
        return 1;
    }

    uint64_t *pd = (uint64_t *)(uintptr_t)(pdpt_entry & PTE_ADDR_4K);
    uint64_t pd_entry = pd[pd_index];
    if ((pd_entry & PTE_PRESENT) == 0) {
        return 0;
    }
    if ((pd_entry & PTE_HUGE) != 0) {
        *phys_out = (pd_entry & PTE_ADDR_2M) | (virt & 0x1FFFFFULL);
        return 1;
    }

    uint64_t *pt = (uint64_t *)(uintptr_t)(pd_entry & PTE_ADDR_4K);
    uint64_t pt_entry = pt[pt_index];
    if ((pt_entry & PTE_PRESENT) == 0) {
        return 0;
    }

    *phys_out = (pt_entry & PTE_ADDR_4K) | (virt & 0xFFFULL);
    return 1;
}

void vmm_invlpg(uint64_t virt)
{
    __asm__ volatile("invlpg (%0)" : : "r"(virt) : "memory");
}

uint64_t vmm_kernel_pml4_phys(void)
{
    return (uint64_t)(uintptr_t)kernel_pml4;
}

int vmm_identity_range(uint64_t address, uint64_t length)
{
    if (length == 0) {
        return 0;
    }
    if (address >= VMM_IDENTITY_LIMIT) {
        return 0;
    }

    return length <= VMM_IDENTITY_LIMIT - address;
}
