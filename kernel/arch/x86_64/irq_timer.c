#include "irq_timer.h"
#include "io.h"
#include "serial.h"

#define IRQ_COUNT 16U
#define IRQ_BASE 32U

#define PIC1_CMD 0x20
#define PIC1_DATA 0x21
#define PIC2_CMD 0xA0
#define PIC2_DATA 0xA1
#define PIC_EOI 0x20

#define PIT_CHANNEL0 0x40
#define PIT_COMMAND 0x43
#define PIT_BASE_HZ 1193182ULL

#define MSR_IA32_APIC_BASE 0x1BULL
#define APIC_BASE_ENABLE (1ULL << 11)
#define APIC_BASE_ADDR_MASK 0x000FFFFFFFFFF000ULL
#define APIC_DEFAULT_BASE 0xFEE00000ULL

#define APIC_REG_ID 0x20U
#define APIC_REG_VERSION 0x30U
#define APIC_REG_TPR 0x80U
#define APIC_REG_EOI 0xB0U
#define APIC_REG_SVR 0xF0U
#define APIC_REG_LVT_TIMER 0x320U
#define APIC_REG_TIMER_INITIAL 0x380U
#define APIC_REG_TIMER_DIVIDE 0x3E0U
#define APIC_TIMER_VECTOR IRQ_BASE
#define APIC_SVR_ENABLE 0x100U
#define APIC_LVT_MASKED 0x10000U

#define IOAPIC_BASE 0xFEC00000ULL
#define IOAPIC_REG_SELECT 0x00U
#define IOAPIC_REG_WINDOW 0x10U
#define IOAPIC_REG_VERSION 0x01U
#define IOAPIC_ROUTE_GSI 16U
#define IOAPIC_ROUTE_VECTOR 0x40U

static volatile uint64_t irq_counts[IRQ_COUNT];
static volatile uint64_t irq_total;
static volatile uint64_t irq_last_vector;

static void io_wait(void)
{
    outb(0x80, 0);
}

static void pic_remap(void)
{
    outb(PIC1_CMD, 0x11);
    io_wait();
    outb(PIC2_CMD, 0x11);
    io_wait();
    outb(PIC1_DATA, 0x20);
    io_wait();
    outb(PIC2_DATA, 0x28);
    io_wait();
    outb(PIC1_DATA, 0x04);
    io_wait();
    outb(PIC2_DATA, 0x02);
    io_wait();
    outb(PIC1_DATA, 0x01);
    io_wait();
    outb(PIC2_DATA, 0x01);
    io_wait();

    outb(PIC1_DATA, 0xFE);
    outb(PIC2_DATA, 0xFF);
}

static void pit_program(uint32_t hz)
{
    uint64_t divisor = PIT_BASE_HZ / hz;

    if (divisor == 0) {
        divisor = 1;
    }
    if (divisor > 0xFFFF) {
        divisor = 0xFFFF;
    }

    outb(PIT_COMMAND, 0x36);
    outb(PIT_CHANNEL0, (uint8_t)(divisor & 0xFF));
    outb(PIT_CHANNEL0, (uint8_t)((divisor >> 8) & 0xFF));
}

static void pic_irq_enable(uint32_t irq, int enabled)
{
    uint16_t port = irq < 8 ? PIC1_DATA : PIC2_DATA;
    uint8_t bit = (uint8_t)(irq < 8 ? irq : irq - 8);
    uint8_t mask = inb(port);

    if (enabled) {
        mask = (uint8_t)(mask & ~(1U << bit));
    } else {
        mask = (uint8_t)(mask | (1U << bit));
    }

    outb(port, mask);
}

static inline uint64_t rdmsr(uint32_t msr)
{
    uint32_t low;
    uint32_t high;

    __asm__ volatile("rdmsr" : "=a"(low), "=d"(high) : "c"(msr) : "memory");
    return ((uint64_t)high << 32) | low;
}

static inline void wrmsr(uint32_t msr, uint64_t value)
{
    uint32_t low = (uint32_t)(value & 0xFFFFFFFFULL);
    uint32_t high = (uint32_t)(value >> 32);

    __asm__ volatile("wrmsr" : : "a"(low), "d"(high), "c"(msr) : "memory");
}

static volatile uint32_t *lapic_reg(uint64_t base, uint32_t offset)
{
    return (volatile uint32_t *)(uintptr_t)(base + offset);
}

static uint32_t lapic_read(uint64_t base, uint32_t offset)
{
    return *lapic_reg(base, offset);
}

static void lapic_write(uint64_t base, uint32_t offset, uint32_t value)
{
    *lapic_reg(base, offset) = value;
}

static uint32_t ioapic_read(uint32_t reg)
{
    volatile uint32_t *select = (volatile uint32_t *)(uintptr_t)(IOAPIC_BASE + IOAPIC_REG_SELECT);
    volatile uint32_t *window = (volatile uint32_t *)(uintptr_t)(IOAPIC_BASE + IOAPIC_REG_WINDOW);

    *select = reg;
    return *window;
}

static void ioapic_write(uint32_t reg, uint32_t value)
{
    volatile uint32_t *select = (volatile uint32_t *)(uintptr_t)(IOAPIC_BASE + IOAPIC_REG_SELECT);
    volatile uint32_t *window = (volatile uint32_t *)(uintptr_t)(IOAPIC_BASE + IOAPIC_REG_WINDOW);

    *select = reg;
    *window = value;
}

static int timer_fail(const char *reason)
{
    serial_puts("RBOS_L1_IRQ_TIMER_FAIL ");
    serial_puts(reason);
    serial_puts("\n");
    return -1;
}

void irq_timer_account(uint64_t vector)
{
    if (vector < IRQ_BASE || vector >= IRQ_BASE + IRQ_COUNT) {
        return;
    }

    irq_counts[vector - IRQ_BASE]++;
    irq_total++;
    irq_last_vector = vector;
}

uint64_t irq_timer_ticks(void)
{
    return irq_counts[IRQ_TIMER_IRQ];
}

uint64_t irq_timer_irq_count(uint32_t irq)
{
    if (irq >= IRQ_COUNT) {
        return 0;
    }

    return irq_counts[irq];
}

void irq_timer_reset_counters(void)
{
    for (uint32_t irq = 0; irq < IRQ_COUNT; ++irq) {
        irq_counts[irq] = 0;
    }
    irq_total = 0;
    irq_last_vector = 0;
}

static int wait_for_tick(uint64_t target, uint64_t spin_limit)
{
    uint64_t start = irq_counts[IRQ_TIMER_IRQ];

    __asm__ volatile("sti" : : : "memory");
    for (uint64_t spin = 0; spin < spin_limit; ++spin) {
        if (irq_counts[IRQ_TIMER_IRQ] - start >= target) {
            __asm__ volatile("cli" : : : "memory");
            return 0;
        }
        __asm__ volatile("pause" : : : "memory");
    }
    __asm__ volatile("cli" : : : "memory");
    return -1;
}

int irq_timer_selftest(void)
{
    uint64_t lapic_base;
    uint64_t lapic_addr;
    uint32_t apic_id;
    uint32_t apic_version;
    uint32_t ioapic_version;
    uint32_t saved_low;
    uint32_t saved_high;
    uint64_t ticks_before;
    uint64_t ticks_after;

    pic_remap();
    if (inb(PIC1_DATA) != 0xFE || inb(PIC2_DATA) != 0xFF) {
        return timer_fail("pic_mask_readback");
    }
    serial_puts("RBOS_L1_IRQ_PIC_REMAP_OK BASE=20 SLAVE=28\n");

    pit_program(IRQ_TIMER_HZ);
    serial_puts("RBOS_L1_IRQ_PIT_OK HZ=64\n");

    irq_timer_reset_counters();
    if (wait_for_tick(3, 50000000) != 0) {
        return timer_fail("pit_irq_timeout");
    }
    if (irq_timer_ticks() < 3 || irq_last_vector != IRQ_BASE) {
        return timer_fail("pit_irq_count");
    }
    serial_puts("RBOS_L1_IRQ_PIC_OK TICKS=");
    serial_write_hex(irq_timer_ticks());
    serial_puts("\n");

    lapic_base = rdmsr((uint32_t)MSR_IA32_APIC_BASE);
    if ((lapic_base & APIC_BASE_ENABLE) == 0) {
        wrmsr((uint32_t)MSR_IA32_APIC_BASE, lapic_base | APIC_BASE_ENABLE);
        lapic_base = rdmsr((uint32_t)MSR_IA32_APIC_BASE);
    }

    if ((lapic_base & APIC_BASE_ENABLE) == 0) {
        serial_puts("RBOS_L1_IRQ_APIC_ABSENT\n");
        serial_puts("RBOS_L1_IRQ_TIMER_OK MODE=PIC\n");
        return 0;
    }

    lapic_addr = lapic_base & APIC_BASE_ADDR_MASK;
    if (lapic_addr == 0) {
        lapic_addr = APIC_DEFAULT_BASE;
    }
    if (lapic_addr == 0xFFFFFFFFULL) {
        return timer_fail("apic_mmio_unmapped");
    }

    lapic_write(lapic_addr, APIC_REG_TPR, 0);
    lapic_write(lapic_addr, APIC_REG_SVR, APIC_SVR_ENABLE | 0xFFU);

    apic_id = lapic_read(lapic_addr, APIC_REG_ID) >> 24;
    apic_version = lapic_read(lapic_addr, APIC_REG_VERSION) & 0xFFU;
    if (apic_version == 0 || apic_version == 0xFFU) {
        return timer_fail("apic_id_readback");
    }
    serial_puts("RBOS_L1_IRQ_APIC_OK ID=");
    serial_write_hex(apic_id);
    serial_puts(" VERSION=");
    serial_write_hex(apic_version);
    serial_puts("\n");

    ioapic_version = ioapic_read(IOAPIC_REG_VERSION);
    if (ioapic_version == 0 || ioapic_version == 0xFFFFFFFFU) {
        return timer_fail("ioapic_id_readback");
    }

    saved_low = ioapic_read(0x10U + IOAPIC_ROUTE_GSI * 2U);
    saved_high = ioapic_read(0x10U + IOAPIC_ROUTE_GSI * 2U + 1U);
    ioapic_write(0x10U + IOAPIC_ROUTE_GSI * 2U + 1U, apic_id << 24);
    ioapic_write(0x10U + IOAPIC_ROUTE_GSI * 2U,
                 IOAPIC_ROUTE_VECTOR | APIC_LVT_MASKED);
    if ((ioapic_read(0x10U + IOAPIC_ROUTE_GSI * 2U) & 0xFFU) != IOAPIC_ROUTE_VECTOR) {
        return timer_fail("ioapic_route_readback");
    }
    ioapic_write(0x10U + IOAPIC_ROUTE_GSI * 2U, saved_low);
    ioapic_write(0x10U + IOAPIC_ROUTE_GSI * 2U + 1U, saved_high);
    serial_puts("RBOS_L1_IRQ_IOAPIC_OK GSI=10 VECTOR=40\n");

    pic_irq_enable(IRQ_TIMER_IRQ, 0);
    ticks_before = irq_timer_ticks();
    lapic_write(lapic_addr, APIC_REG_TIMER_DIVIDE, 0x3U);
    lapic_write(lapic_addr, APIC_REG_LVT_TIMER, APIC_TIMER_VECTOR);
    lapic_write(lapic_addr, APIC_REG_TIMER_INITIAL, 0x000F4240U);

    __asm__ volatile("sti" : : : "memory");
    for (uint64_t spin = 0; spin < 200000000ULL; ++spin) {
        if (irq_timer_ticks() > ticks_before) {
            break;
        }
        __asm__ volatile("pause" : : : "memory");
    }
    __asm__ volatile("cli" : : : "memory");
    ticks_after = irq_timer_ticks();

    lapic_write(lapic_addr, APIC_REG_LVT_TIMER, APIC_TIMER_VECTOR | APIC_LVT_MASKED);
    lapic_write(lapic_addr, APIC_REG_TIMER_INITIAL, 0);
    lapic_write(lapic_addr, APIC_REG_EOI, 0);

    pic_remap();
    pit_program(IRQ_TIMER_HZ);

    if (ticks_after <= ticks_before) {
        return timer_fail("apic_timer_timeout");
    }
    serial_puts("RBOS_L1_IRQ_APIC_TIMER_OK TICKS=");
    serial_write_hex(ticks_after - ticks_before);
    serial_puts("\n");

    serial_puts("RBOS_L1_IRQ_TIMER_OK MODE=PIC+APIC\n");
    return 0;
}
