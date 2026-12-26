#include "idt.h"
#include "elf.h"
#include "gdt.h"
#include "irq_timer.h"
#include "mmap.h"
#include "sched.h"
#include "serial.h"
#include "smp.h"
#include "uaccess.h"

#define IDT_VECTOR_COUNT 256
#define IDT_EXCEPTION_COUNT 32
#define KERNEL_CODE_SELECTOR 0x08
#define IDT_INTERRUPT_GATE 0x8E
#define IDT_USER_INTERRUPT_GATE 0xEE
#define IDT_IRQ_COUNT 16
#define IDT_IRQ_BASE 32
#define IDT_RING3_TEST_VECTOR 0x80

extern void *isr_table[IDT_EXCEPTION_COUNT];
extern void *irq_table[IDT_IRQ_COUNT];
extern void ring3_gate(void);
extern void elf64_exit_gate(void);
extern void smp_ipi_isr(void);
extern void smp_ap_timer_isr(void);
extern void isr_spurious(void);

static struct idt_entry idt[IDT_VECTOR_COUNT];
static struct idt_pointer idt_pointer;

static void idt_set_gate(int vector, uint64_t handler, uint16_t selector,
                         uint8_t type_attr)
{
    idt[vector].offset_low = (uint16_t)(handler & 0xFFFF);
    idt[vector].selector = selector;
    idt[vector].ist = 0;
    idt[vector].type_attr = type_attr;
    idt[vector].offset_middle = (uint16_t)((handler >> 16) & 0xFFFF);
    idt[vector].offset_high = (uint32_t)((handler >> 32) & 0xFFFFFFFF);
    idt[vector].reserved = 0;
}

void isr_dispatch(uint64_t vector, uint64_t error_code, uint64_t *frame)
{
    if (vector == 3) {
        serial_puts("RBOS_L1_IDT_OK\n");
        return;
    }

    if (vector == 14) {
        uint64_t fault_addr;

        __asm__ volatile("mov %%cr2, %0" : "=r"(fault_addr) : : "memory");
        if (uaccess_probe_recover(frame, fault_addr, error_code) == 0) {
            return;
        }
        if (mmap_handle_page_fault(fault_addr, error_code) == 0) {
            return;
        }

        /*
         * A rejected user-space fault must never take the kernel down.
         * Early ring-3 probes install a recovery hook; once the scheduler
         * is live the faulting task is terminated and the CPU reschedules.
         */
        if ((error_code & 4ULL) != 0) {
            if (gdt_ring3_fault_recover(frame, fault_addr, error_code) == 0) {
                return;
            }
            (void)sched_user_fault(fault_addr, error_code);
        }
    }

    if (vector >= IDT_IRQ_BASE && vector < IDT_IRQ_BASE + IDT_IRQ_COUNT) {
        irq_timer_account(vector);
        sched_irq_dispatch(vector);
        return;
    }

    if (vector == SMP_IPI_VECTOR) {
        smp_handle_ipi();
        return;
    }

    if (vector == SMP_AP_TIMER_VECTOR) {
        smp_handle_ap_timer();
        return;
    }

    serial_puts("RBOS_L1_EXCEPTION vector=");
    serial_write_hex(vector);
    serial_puts(" error=");
    serial_write_hex(error_code);
    if (vector == 14 && frame != 0) {
        uint64_t cr2;
        __asm__ volatile("mov %%cr2, %0" : "=r"(cr2) : : "memory");
        serial_puts(" addr=");
        serial_write_hex(cr2);
        serial_puts(" rip=");
        serial_write_hex(frame[2]);
        serial_puts(" cs=");
        serial_write_hex(frame[3]);
    }
    serial_puts("\n");

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

void idt_init(void)
{
    for (int vector = 0; vector < IDT_VECTOR_COUNT; ++vector) {
        idt_set_gate(vector, 0, 0, 0);
    }

    for (int vector = 0; vector < IDT_EXCEPTION_COUNT; ++vector) {
        idt_set_gate(vector, (uint64_t)isr_table[vector],
                     KERNEL_CODE_SELECTOR, IDT_INTERRUPT_GATE);
    }

    for (int vector = 0; vector < IDT_IRQ_COUNT; ++vector) {
        idt_set_gate(IDT_IRQ_BASE + vector, (uint64_t)irq_table[vector],
                     KERNEL_CODE_SELECTOR, IDT_INTERRUPT_GATE);
    }

    idt_set_gate(IDT_RING3_TEST_VECTOR, (uint64_t)ring3_gate,
                 KERNEL_CODE_SELECTOR, IDT_USER_INTERRUPT_GATE);

    idt_set_gate(ELF64_EXIT_VECTOR, (uint64_t)elf64_exit_gate,
                 KERNEL_CODE_SELECTOR, IDT_INTERRUPT_GATE);

    idt_set_gate(SMP_IPI_VECTOR, (uint64_t)smp_ipi_isr,
                 KERNEL_CODE_SELECTOR, IDT_INTERRUPT_GATE);
    idt_set_gate(SMP_AP_TIMER_VECTOR, (uint64_t)smp_ap_timer_isr,
                 KERNEL_CODE_SELECTOR, IDT_INTERRUPT_GATE);
    idt_set_gate(SMP_SPURIOUS_VECTOR, (uint64_t)isr_spurious,
                 KERNEL_CODE_SELECTOR, IDT_INTERRUPT_GATE);

    idt_pointer.limit = (uint16_t)(sizeof(idt) - 1);
    idt_pointer.base = (uint64_t)&idt[0];

    __asm__ volatile("lidt %0" : : "m"(idt_pointer) : "memory");
}

void idt_load(void)
{
    __asm__ volatile("lidt %0" : : "m"(idt_pointer) : "memory");
}
