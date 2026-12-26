#include "mem.h"
#include "heap.h"
#include "memmap.h"
#include "mmap.h"
#include "pmm.h"
#include "serial.h"
#include "vmm.h"

#define KERNEL_HEAP_BYTES (512ULL * 1024ULL)

int mem_init(uint32_t magic, uintptr_t multiboot_info)
{
    if (vmm_init() != 0) {
        serial_puts("RBOS_L2_PAGING_INIT_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L2_PAGING_INIT_OK\n");

    if (memmap_parse(magic, multiboot_info) != 0) {
        serial_puts("RBOS_L2_MEMMAP_PARSE_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L2_MEMMAP_PARSE_OK\n");

    if (pmm_init() != 0) {
        serial_puts("RBOS_L2_PMM_INIT_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L2_PMM_INIT_OK\n");

    if (heap_init(KERNEL_HEAP_BYTES) != 0) {
        serial_puts("RBOS_L2_HEAP_INIT_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L2_HEAP_INIT_OK\n");

    if (mmap_init() != 0) {
        serial_puts("RBOS_L2_MMAP_INIT_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L2_MMAP_INIT_OK\n");

    return 0;
}
