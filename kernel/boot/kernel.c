#include <stdint.h>

#include "acpi.h"
#include "drivers_selftest.h"
#include "entropy.h"
#include "fs_selftest.h"
#include "futex.h"
#include "futex_selftest.h"
#include "gdt.h"
#include "idt.h"
#include "io.h"
#include "irq_timer.h"
#include "mem.h"
#include "mem_selftest.h"
#include "mmap.h"
#include "net.h"
#include "sched_selftest.h"
#include "serial.h"
#include "signal.h"
#include "signal_selftest.h"
#include "smp.h"
#include "vm_guard.h"

extern void boot_halt(void);

#define MULTIBOOT2_BOOT_MAGIC 0x36D76289u

void kernel_poweroff(void)
{
    acpi_poweroff();

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

void kernel_main(uint32_t magic, uint32_t multiboot_info)
{
    serial_init();

    serial_puts("RBOS_L1_SERIAL_OK\n");
    serial_puts("RBOS_L1_MULTIBOOT_MAGIC=");
    serial_write_hex(magic);
    serial_puts(" INFO=");
    serial_write_hex(multiboot_info);
    serial_puts("\n");

    gdt_init();
    serial_puts("RBOS_L1_GDT_OK\n");

    idt_init();
    serial_puts("RBOS_L1_IDT_INIT_OK\n");

    /* Deliberate software breakpoint proves the IDT is live. */
    __asm__ volatile("int $3" : : : "memory");
    serial_puts("RBOS_L1_IDT_RETURN_OK\n");

    serial_puts("RBOS_L1_BOOT_OK\n");

    if (magic != MULTIBOOT2_BOOT_MAGIC) {
        serial_puts("RBOS_L1_WARN_BAD_MAGIC\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (mem_init(magic, (uintptr_t)multiboot_info) != 0) {
        serial_puts("RBOS_L2_INIT_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (mem_selftest() != 0) {
        serial_puts("RBOS_L2_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (mmap_selftest() != 0) {
        serial_puts("RBOS_L2_MMAP_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L2_MMAP_BOOT_OK\n");

    if (vm_guard_selftest() != 0) {
        serial_puts("RBOS_L2_VMGUARD_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L2_VMGUARD_BOOT_OK\n");

    serial_puts("RBOS_L2_BOOT_OK\n");
    serial_flush();

    if (entropy_init() != 0) {
        serial_puts("RBOS_L4_ENTROPY_INIT_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L4_ENTROPY_INIT_OK SOURCES=tsc+stack\n");
    serial_flush();

    if (gdt_selftest() != 0) {
        serial_puts("RBOS_L1_GDT_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (irq_timer_selftest() != 0) {
        serial_puts("RBOS_L1_IRQ_TIMER_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (smp_init() != 0) {
        serial_puts("RBOS_L1_SMP_SKIP\n");
        serial_flush();
    }

    if (drivers_selftest() != 0) {
        serial_puts("RBOS_L4_DRIVERS_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (net_selftest() != 0) {
        serial_puts("RBOS_L5_NET_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L5_NET_BOOT_OK\n");
    serial_flush();

    if (fs_selftest() != 0) {
        serial_puts("RBOS_L5_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }

    if (signal_init() != 0) {
        serial_puts("RBOS_L3_SIGNAL_INIT_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L3_SIGNAL_INIT_OK\n");

    if (signal_selftest() != 0) {
        serial_puts("RBOS_L3_SIGNAL_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L3_SIGNAL_BOOT_OK\n");
    serial_flush();

    if (futex_init() != 0) {
        serial_puts("RBOS_L3_FUTEX_INIT_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L3_FUTEX_INIT_OK\n");

    if (futex_selftest() != 0) {
        serial_puts("RBOS_L3_FUTEX_SELFTEST_FAIL\n");
        serial_flush();
        kernel_poweroff();
        boot_halt();
    }
    serial_puts("RBOS_L3_FUTEX_BOOT_OK\n");
    serial_flush();

    sched_demo_start();

    kernel_poweroff();
    boot_halt();
}
