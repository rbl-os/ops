#include "vm_guard.h"

#include "gdt.h"
#include "mmap.h"
#include "serial.h"
#include "uaccess.h"
#include "vmm.h"

#define VM_GUARD_FAULT_PRESENT (1ULL << 0)
#define VM_GUARD_FAULT_WRITE (1ULL << 1)
#define VM_GUARD_FAULT_USER (1ULL << 2)

static int vm_guard_fail(const char *stage)
{
    serial_puts("RBOS_L2_VMGUARD_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    return -1;
}

static int vm_guard_test_mprotect(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *base;
    uint8_t scratch[8];
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t fault_addr = 0;
    uint64_t fault_error = 0;
    uint64_t guard = 0;

    if (space == 0) {
        return vm_guard_fail("prot_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return vm_guard_fail("prot_bind");
    }

    base = (volatile uint8_t *)mmap_anon(space, 3 * MMAP_PAGE_SIZE,
                                         MMAP_PROT_READ |
                                             MMAP_PROT_WRITE |
                                             MMAP_MAP_ANONYMOUS |
                                             MMAP_MAP_PRIVATE);
    if (base == 0) {
        return vm_guard_fail("prot_map");
    }

    base[0] = 0x11;
    base[MMAP_PAGE_SIZE] = 0x22;
    base[2 * MMAP_PAGE_SIZE] = 0x33;

    if (mmap_mprotect(space, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                      MMAP_PAGE_SIZE, MMAP_PROT_READ) != 0) {
        return vm_guard_fail("prot_readonly");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE), &phys,
                       &flags) == 0 ||
        (flags & VMM_FLAG_WRITABLE) != 0) {
        return vm_guard_fail("prot_readonly_pte");
    }
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE),
                              GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return vm_guard_fail("prot_readonly_probe");
    }
    if (fault_addr != (uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE) ||
        (fault_error & (VM_GUARD_FAULT_PRESENT | VM_GUARD_FAULT_WRITE |
                        VM_GUARD_FAULT_USER)) !=
            (VM_GUARD_FAULT_PRESENT | VM_GUARD_FAULT_WRITE |
             VM_GUARD_FAULT_USER) ||
        base[MMAP_PAGE_SIZE] != 0x22) {
        return vm_guard_fail("prot_readonly_state");
    }
    base[0] = 0x44;
    base[2 * MMAP_PAGE_SIZE] = 0x55;
    if (base[0] != 0x44 || base[2 * MMAP_PAGE_SIZE] != 0x55) {
        return vm_guard_fail("prot_neighbors");
    }

    serial_puts("RBOS_L2_VMGUARD_MPROTECT_OK\n");

    if (mmap_mprotect(space, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                      MMAP_PAGE_SIZE, MMAP_PROT_NONE) != 0) {
        return vm_guard_fail("guard_mprotect");
    }
    if (vmm_translate((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE), &phys) !=
        0) {
        return vm_guard_fail("guard_unmapped");
    }

    fault_addr = 0;
    fault_error = 0;
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE),
                              GDT_RING3_FAULT_READ, &fault_addr,
                              &fault_error) != 0) {
        return vm_guard_fail("guard_read_probe");
    }
    guard = fault_error;
    if (fault_addr != (uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE) ||
        (guard & (VM_GUARD_FAULT_PRESENT | VM_GUARD_FAULT_USER)) !=
            VM_GUARD_FAULT_USER) {
        return vm_guard_fail("guard_read_state");
    }
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE),
                              GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return vm_guard_fail("guard_write_probe");
    }
    if (copy_from_user(scratch, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                       sizeof(scratch)) == 0 ||
        copy_to_user((void *)(uintptr_t)(base + MMAP_PAGE_SIZE), scratch,
                     sizeof(scratch)) == 0) {
        return vm_guard_fail("guard_copy");
    }

    if (mmap_mprotect(space, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                      MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE) != 0) {
        return vm_guard_fail("guard_restore");
    }
    if (base[MMAP_PAGE_SIZE] != 0x22) {
        return vm_guard_fail("guard_restore_data");
    }

    if (mmap_mprotect(space, (void *)(uintptr_t)base, MMAP_PAGE_SIZE,
                      0x80000000u) == 0 ||
        mmap_mprotect(space, 0, MMAP_PAGE_SIZE, MMAP_PROT_READ) == 0 ||
        mmap_mprotect(space, (void *)(uintptr_t)base, 4 * MMAP_PAGE_SIZE,
                      MMAP_PROT_READ) == 0) {
        return vm_guard_fail("guard_invalid");
    }

    serial_puts("RBOS_L2_VMGUARD_GUARD_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return vm_guard_fail("prot_destroy");
    }

    return 0;
}

static int vm_guard_test_stack(void)
{
    struct mmap_space *space = mmap_space_create();
    uint8_t *top;
    uint8_t *base;
    uint64_t phys = 0;
    uint64_t fault_addr = 0;
    uint64_t fault_error = 0;
    uint64_t grows_before;
    size_t stack_size = 4 * MMAP_PAGE_SIZE;

    if (space == 0) {
        return vm_guard_fail("stack_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return vm_guard_fail("stack_bind");
    }

    top = (uint8_t *)mmap_stack(space, stack_size);
    if (top == 0) {
        return vm_guard_fail("stack_create");
    }
    base = top - stack_size;

    if (vmm_translate((uint64_t)(uintptr_t)(top - 8), &phys) != 0) {
        return vm_guard_fail("stack_eager");
    }

    grows_before = mmap_get_stats()->stack_grows;
    top[-8] = 0xA1;
    top[-MMAP_PAGE_SIZE - 8] = 0xA2;
    if (top[-8] != 0xA1 || top[-MMAP_PAGE_SIZE - 8] != 0xA2) {
        return vm_guard_fail("stack_data");
    }
    if (mmap_get_stats()->stack_grows < grows_before + 2ULL) {
        return vm_guard_fail("stack_grow_count");
    }
    if (vmm_translate((uint64_t)(uintptr_t)(top - 8), &phys) == 0 ||
        vmm_translate((uint64_t)(uintptr_t)(top - MMAP_PAGE_SIZE - 8),
                      &phys) == 0) {
        return vm_guard_fail("stack_present");
    }

    grows_before = mmap_get_stats()->stack_grows;
    if (gdt_ring3_demand_test((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE)) !=
        0) {
        return vm_guard_fail("stack_ring3_grow");
    }
    if (mmap_get_stats()->stack_grows < grows_before + 1ULL) {
        return vm_guard_fail("stack_ring3_count");
    }

    serial_puts("RBOS_L2_VMGUARD_STACK_GROW_OK\n");

    if (vmm_translate((uint64_t)(uintptr_t)base, &phys) != 0) {
        return vm_guard_fail("stack_guard_mapped");
    }
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)base,
                              GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return vm_guard_fail("stack_guard_probe");
    }
    if (fault_addr != (uint64_t)(uintptr_t)base ||
        (fault_error & VM_GUARD_FAULT_USER) == 0) {
        return vm_guard_fail("stack_guard_state");
    }
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)(base - MMAP_PAGE_SIZE),
                              GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return vm_guard_fail("stack_underflow_probe");
    }
    if (gdt_ring3_fault_probe((uint64_t)(uintptr_t)top,
                              GDT_RING3_FAULT_WRITE, &fault_addr,
                              &fault_error) != 0) {
        return vm_guard_fail("stack_overflow_probe");
    }

    serial_puts("RBOS_L2_VMGUARD_STACK_GUARD_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return vm_guard_fail("stack_destroy");
    }

    return 0;
}

static int vm_guard_test_cow_mprotect(void)
{
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint8_t *parent_page;
    uint8_t *child_page;
    uint64_t old_phys = 0;
    uint64_t phys = 0;
    uint64_t flags = 0;

    if (parent == 0 || child == 0) {
        return vm_guard_fail("cow_space");
    }
    if (mmap_set_current_space(parent) != 0) {
        return vm_guard_fail("cow_bind_parent");
    }

    parent_page = (volatile uint8_t *)mmap_anon(
        parent, MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (parent_page == 0) {
        return vm_guard_fail("cow_map");
    }
    parent_page[0] = 0x5A;
    if (vmm_query_page((uint64_t)(uintptr_t)parent_page, &old_phys,
                       &flags) != 1) {
        return vm_guard_fail("cow_query_parent");
    }
    if (mmap_fork(parent, child) != 0) {
        return vm_guard_fail("cow_fork");
    }

    child_page = (uint8_t *)mmap_area_base(child, 0);
    if (child_page == 0) {
        return vm_guard_fail("cow_child_base");
    }

    if (mmap_mprotect(parent, (void *)(uintptr_t)parent_page, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE) != 0) {
        return vm_guard_fail("cow_mprotect");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)parent_page, &phys, &flags) != 1 ||
        (flags & VMM_FLAG_WRITABLE) != 0) {
        return vm_guard_fail("cow_mprotect_shared");
    }

    parent_page[0] = 0xA5;
    if (parent_page[0] != 0xA5 || child_page[0] != 0x5A) {
        return vm_guard_fail("cow_isolation");
    }
    phys = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)parent_page, &phys, &flags) != 1 ||
        phys == old_phys) {
        return vm_guard_fail("cow_copy_frame");
    }
    phys = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)child_page, &phys, &flags) != 1 ||
        phys != old_phys || (flags & VMM_FLAG_WRITABLE) != 0) {
        return vm_guard_fail("cow_child_frame");
    }

    serial_puts("RBOS_L2_VMGUARD_COW_MPROTECT_OK\n");

    if (mmap_space_destroy(child) != 0) {
        return vm_guard_fail("cow_destroy_child");
    }
    if (mmap_space_destroy(parent) != 0) {
        return vm_guard_fail("cow_destroy_parent");
    }

    return 0;
}

static int vm_guard_test_fork_protnone(void)
{
    struct mmap_space *parent = mmap_space_create();
    struct mmap_space *child = mmap_space_create();
    volatile uint8_t *parent_page;
    uint8_t *child_page;
    uint64_t old_phys = 0;
    uint64_t phys = 0;
    uint64_t flags = 0;

    if (parent == 0 || child == 0) {
        return vm_guard_fail("nonespace");
    }
    if (mmap_set_current_space(parent) != 0) {
        return vm_guard_fail("none_bind_parent");
    }

    parent_page = (volatile uint8_t *)mmap_anon(
        parent, 2 * MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (parent_page == 0) {
        return vm_guard_fail("none_map");
    }
    parent_page[0] = 0x11;
    parent_page[MMAP_PAGE_SIZE] = 0x22;
    if (vmm_query_page((uint64_t)(uintptr_t)(parent_page + MMAP_PAGE_SIZE),
                       &old_phys, &flags) != 1) {
        return vm_guard_fail("none_query_parent");
    }

    if (mmap_mprotect(parent,
                      (void *)(uintptr_t)(parent_page + MMAP_PAGE_SIZE),
                      MMAP_PAGE_SIZE, MMAP_PROT_NONE) != 0) {
        return vm_guard_fail("none_guard");
    }
    if (mmap_fork(parent, child) != 0) {
        return vm_guard_fail("none_fork");
    }

    child_page = (uint8_t *)mmap_area_base(child, 0);
    if (child_page == 0) {
        return vm_guard_fail("none_child_base");
    }
    child_page += MMAP_PAGE_SIZE;

    if (mmap_mprotect(child, (void *)(uintptr_t)child_page, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE) != 0) {
        return vm_guard_fail("none_child_restore");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)child_page, &phys, &flags) != 1 ||
        phys != old_phys || (flags & VMM_FLAG_WRITABLE) != 0) {
        return vm_guard_fail("none_child_shared");
    }

    if (mmap_set_current_space(child) != 0) {
        return vm_guard_fail("none_bind_child");
    }
    child_page[0] = 0x33;
    if (child_page[0] != 0x33) {
        return vm_guard_fail("none_child_write");
    }
    if (mmap_set_current_space(parent) != 0) {
        return vm_guard_fail("none_bind_parent_again");
    }
    if (mmap_mprotect(parent,
                      (void *)(uintptr_t)(parent_page + MMAP_PAGE_SIZE),
                      MMAP_PAGE_SIZE, MMAP_PROT_READ) != 0) {
        return vm_guard_fail("none_parent_read");
    }
    if (parent_page[MMAP_PAGE_SIZE] != 0x22) {
        return vm_guard_fail("none_parent_lost");
    }

    serial_puts("RBOS_L2_VMGUARD_FORK_PROTNONE_OK\n");

    if (mmap_space_destroy(child) != 0) {
        return vm_guard_fail("none_destroy_child");
    }
    if (mmap_space_destroy(parent) != 0) {
        return vm_guard_fail("none_destroy_parent");
    }

    return 0;
}

static int vm_guard_test_access_modes(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *write_only;
    volatile uint8_t *exec_only;
    uint64_t phys = 0;
    uint64_t flags = 0;

    if (space == 0) {
        return vm_guard_fail("mode_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return vm_guard_fail("mode_bind");
    }

    write_only = (volatile uint8_t *)mmap_anon(
        space, 2 * MMAP_PAGE_SIZE,
        MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (write_only == 0) {
        return vm_guard_fail("mode_write_map");
    }
    write_only[0] = 0x7E;
    if (write_only[0] != 0x7E) {
        return vm_guard_fail("mode_write_data");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)write_only, &phys, &flags) != 1 ||
        (flags & VMM_FLAG_WRITABLE) == 0) {
        return vm_guard_fail("mode_write_flags");
    }
    if (mmap_handle_page_fault(
            (uint64_t)(uintptr_t)(write_only + MMAP_PAGE_SIZE), 0) == 0) {
        return vm_guard_fail("mode_write_read_accept");
    }

    serial_puts("RBOS_L2_VMGUARD_WRITEONLY_OK\n");

    exec_only = (volatile uint8_t *)mmap_anon(
        space, MMAP_PAGE_SIZE,
        MMAP_PROT_EXEC | MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (exec_only == 0) {
        return vm_guard_fail("mode_exec_map");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)exec_only,
                               (1ULL << 4)) != 0) {
        return vm_guard_fail("mode_exec_demand");
    }
    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)exec_only, &phys, &flags) != 1 ||
        (flags & VMM_FLAG_NX) != 0) {
        return vm_guard_fail("mode_exec_flags");
    }
    if (mmap_handle_page_fault((uint64_t)(uintptr_t)exec_only, 0) == 0) {
        return vm_guard_fail("mode_exec_read_accept");
    }

    serial_puts("RBOS_L2_VMGUARD_EXECONLY_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return vm_guard_fail("mode_destroy");
    }

    return 0;
}

static int vm_guard_test_mprotect_partial(void)
{
    struct mmap_space *space = mmap_space_create();
    volatile uint8_t *base;
    uint64_t flags = 0;
    uint64_t phys = 0;

    if (space == 0) {
        return vm_guard_fail("partial_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return vm_guard_fail("partial_bind");
    }

    base = (volatile uint8_t *)mmap_anon(
        space, 3 * MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (base == 0) {
        return vm_guard_fail("partial_map");
    }
    base[0] = 0x61;
    base[MMAP_PAGE_SIZE] = 0x62;
    base[2 * MMAP_PAGE_SIZE] = 0x63;

    if (mmap_mprotect(space, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                      MMAP_PAGE_SIZE, MMAP_PROT_READ) != 0) {
        return vm_guard_fail("partial_readonly");
    }
    if (mmap_unmap(space, (void *)(uintptr_t)(base + 2 * MMAP_PAGE_SIZE),
                   MMAP_PAGE_SIZE) != 0) {
        return vm_guard_fail("partial_retire");
    }
    if (mmap_mprotect(space, (void *)(uintptr_t)(base + MMAP_PAGE_SIZE),
                      2 * MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE) == 0) {
        return vm_guard_fail("partial_accept");
    }

    flags = 0;
    if (vmm_query_page((uint64_t)(uintptr_t)(base + MMAP_PAGE_SIZE), &phys,
                       &flags) != 1 ||
        (flags & VMM_FLAG_WRITABLE) != 0 ||
        base[MMAP_PAGE_SIZE] != 0x62 || base[0] != 0x61) {
        return vm_guard_fail("partial_rolled_back");
    }

    serial_puts("RBOS_L2_VMGUARD_MPROTECT_PARTIAL_OK\n");

    if (mmap_space_destroy(space) != 0) {
        return vm_guard_fail("partial_destroy");
    }

    return 0;
}

int vm_guard_selftest(void)
{
    const struct mmap_stats *stats;

    if (uaccess_init() != 0) {
        return vm_guard_fail("uaccess_init");
    }
    if (vm_guard_test_mprotect() != 0) {
        return -1;
    }
    if (vm_guard_test_stack() != 0) {
        return -1;
    }
    if (vm_guard_test_cow_mprotect() != 0) {
        return -1;
    }
    if (vm_guard_test_fork_protnone() != 0) {
        return -1;
    }
    if (vm_guard_test_access_modes() != 0) {
        return -1;
    }
    if (vm_guard_test_mprotect_partial() != 0) {
        return -1;
    }
    if (uaccess_selftest() != 0) {
        return -1;
    }

    if (uaccess_smap_supported() != 0) {
        if (uaccess_smap_enable() != 0) {
            return vm_guard_fail("smap_lifetime_enable");
        }
        if (uaccess_smap_verify() == 0) {
            return vm_guard_fail("smap_lifetime_verify");
        }
        serial_puts("RBOS_L2_VMGUARD_SMAP_LIFETIME_OK CR4_SMAP=1\n");
    } else {
        serial_puts("RBOS_L2_VMGUARD_SMAP_LIFETIME_SKIP\n");
    }

    stats = mmap_get_stats();
    serial_puts("RBOS_L2_VMGUARD_SELFTEST_OK MPROTECT=");
    serial_write_hex(stats->mprotects);
    serial_puts(" STACKGROW=");
    serial_write_hex(stats->stack_grows);
    serial_puts(" COPYFROM=");
    serial_write_hex(uaccess_get_stats()->copy_from);
    serial_puts(" COPYTO=");
    serial_write_hex(uaccess_get_stats()->copy_to);
    serial_puts(" REJECT=");
    serial_write_hex(uaccess_get_stats()->rejected);
    serial_puts("\n");

    return 0;
}
