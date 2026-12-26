#include "smp.h"
#include "acpi.h"
#include "gdt.h"
#include "idt.h"
#include "io.h"
#include "memutil.h"
#include "serial.h"
#include "vmm.h"

#define MADT_SIGNATURE "APIC"
#define MADT_HEADER_LENGTH 44u
#define MADT_ENTRY_LAPIC 0u
#define MADT_ENTRY_IOAPIC 1u
#define MADT_ENTRY_LAPIC_OVERRIDE 5u
#define MADT_ENTRY_X2APIC 9u
#define MADT_ENTRY_ENABLED 0x1u

#define MSR_IA32_APIC_BASE 0x1BULL
#define APIC_BASE_ENABLE (1ULL << 11)
#define APIC_BASE_ADDR_MASK 0x000FFFFFFFFFF000ULL
#define APIC_DEFAULT_BASE 0xFEE00000ULL

#define APIC_REG_ID 0x20u
#define APIC_REG_VERSION 0x30u
#define APIC_REG_TPR 0x80u
#define APIC_REG_EOI 0xB0u
#define APIC_REG_SVR 0xF0u
#define APIC_REG_ICR_LOW 0x300u
#define APIC_REG_ICR_HIGH 0x310u
#define APIC_REG_LVT_TIMER 0x320u
#define APIC_REG_TIMER_INITIAL 0x380u
#define APIC_REG_TIMER_DIVIDE 0x3E0u
#define APIC_SVR_ENABLE 0x100u
#define APIC_DELIVERY_STATUS (1u << 12)
#define APIC_ICR_INIT 0x00004500u
#define APIC_ICR_SIPI 0x00004600u
#define APIC_ICR_FIXED 0x00004000u
#define APIC_TIMER_PERIODIC (1u << 17)
#define APIC_TIMER_INITIAL_COUNT 0x000F4240u
#define APIC_TIMER_DIVIDE_BY_16 0x3u

#define SMP_LOCK_ITERATIONS 4096u
#define SMP_TIMER_WAIT_ROUNDS 300u
#define SMP_TIMER_WAIT_STEP_US 10000u

#define SMP_MADT_OK 0
#define SMP_MADT_ERR_LENGTH 1
#define SMP_MADT_ERR_RANGE 2
#define SMP_MADT_ERR_CHECKSUM 3
#define SMP_MADT_ERR_ENTRY 4
#define SMP_MADT_ERR_NO_CPU 5
#define SMP_MADT_ERR_TOO_MANY 6

struct smp_madt_info {
    uint32_t entry_count;
    uint32_t ioapic_count;
    uint32_t ioapic_id;
    uint64_t ioapic_address;
    uint64_t lapic_base;
    uint32_t enabled_cpus;
};

#define SMP_TRAMP_BASE 0x8000ULL
#define SMP_TRAMP_DATA 0x7000ULL
#define SMP_TRAMP_VECTOR 0x08u
#define SMP_TRAMP_MAX_BYTES (0x9F000ULL - SMP_TRAMP_BASE)

#define PIT_BASE_HZ 1193182ULL
#define PIT_CHANNEL2 0x42
#define PIT_COMMAND 0x43
#define PIT_SPEAKER_PORT 0x61

extern uint8_t smp_trampoline_start[];
extern uint8_t smp_trampoline_end[];

static struct smp_cpu cpus[SMP_MAX_CPUS];
static volatile uint32_t ap_started[SMP_MAX_CPUS];
static uint8_t ap_stacks[SMP_MAX_CPUS][SMP_AP_STACK_BYTES]
    __attribute__((aligned(16)));
static uint32_t cpu_count;
static uint64_t lapic_base = APIC_DEFAULT_BASE;
static uint32_t bsp_apic_id;
static volatile uint32_t online_count;
static int smp_ready;
static struct smp_spinlock contention_lock;
static volatile uint64_t contention_counter;
static volatile uint32_t lock_go;
static volatile uint32_t lock_done;
static volatile uint32_t smp_job_generation;
static volatile uint32_t smp_job_done;
static void (*volatile smp_job_fn)(void *);
static void *volatile smp_job_arg;

static __attribute__((noinline)) uint8_t read_u8(uint64_t address)
{
    return *(const volatile uint8_t *)(uintptr_t)address;
}

static __attribute__((noinline)) uint32_t read_u32(uint64_t address)
{
    return *(const volatile uint32_t *)(uintptr_t)address;
}

static __attribute__((noinline)) uint64_t read_u64(uint64_t address)
{
    uint64_t low = read_u32(address);
    uint64_t high = read_u32(address + 4u);

    return low | (high << 32);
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

static uint32_t lapic_read(uint64_t base, uint32_t offset)
{
    return *(volatile uint32_t *)(uintptr_t)(base + offset);
}

static void lapic_write(uint64_t base, uint32_t offset, uint32_t value)
{
    *(volatile uint32_t *)(uintptr_t)(base + offset) = value;
}

void smp_spin_lock(struct smp_spinlock *lock)
{
    while (__atomic_exchange_n(&lock->value, 1u, __ATOMIC_ACQUIRE) != 0) {
        while (__atomic_load_n(&lock->value, __ATOMIC_RELAXED) != 0) {
            __asm__ volatile("pause" : : : "memory");
        }
    }
}

void smp_spin_unlock(struct smp_spinlock *lock)
{
    __atomic_store_n(&lock->value, 0u, __ATOMIC_RELEASE);
}

uint64_t smp_spin_lock_irqsave(struct smp_spinlock *lock)
{
    uint64_t flags;

    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) : : "memory");
    smp_spin_lock(lock);

    return flags;
}

void smp_spin_unlock_irqrestore(struct smp_spinlock *lock, uint64_t flags)
{
    smp_spin_unlock(lock);
    if ((flags & (1ULL << 9)) != 0) {
        __asm__ volatile("sti" : : : "memory");
    }
}

static uint32_t smp_index_for_apic(uint32_t apic_id)
{
    for (uint32_t index = 0; index < cpu_count; ++index) {
        if (cpus[index].apic_id == apic_id ||
            cpus[index].actual_apic_id == apic_id) {
            return index;
        }
    }

    return SMP_MAX_CPUS;
}

/*
 * Exercise the global spinlock from every CPU while also touching that
 * CPU's private lock.  The shared counter can only reach the expected
 * total when the global lock actually serializes all cores.
 */
static void smp_lock_worker(uint32_t index)
{
    for (uint32_t iteration = 0; iteration < SMP_LOCK_ITERATIONS; ++iteration) {
        smp_spin_lock(&contention_lock);
        contention_counter++;
        smp_spin_lock(&cpus[index].lock);
        cpus[index].lock_uses++;
        smp_spin_unlock(&cpus[index].lock);
        smp_spin_unlock(&contention_lock);
    }

    __atomic_add_fetch(&lock_done, 1u, __ATOMIC_ACQ_REL);
}

static void smp_start_ap_timer(uint64_t base)
{
    lapic_write(base, APIC_REG_TIMER_DIVIDE, APIC_TIMER_DIVIDE_BY_16);
    lapic_write(base, APIC_REG_LVT_TIMER,
                SMP_AP_TIMER_VECTOR | APIC_TIMER_PERIODIC);
    lapic_write(base, APIC_REG_TIMER_INITIAL, APIC_TIMER_INITIAL_COUNT);
}

static void smp_delay_us(uint32_t microseconds)
{
    uint64_t ticks;
    uint8_t value;

    if (microseconds == 0) {
        return;
    }
    if (microseconds > 50000u) {
        microseconds = 50000u;
    }

    ticks = (PIT_BASE_HZ * (uint64_t)microseconds) / 1000000ULL;
    if (ticks == 0) {
        ticks = 1;
    }
    if (ticks > 0xFFFF) {
        ticks = 0xFFFF;
    }

    value = inb(PIT_SPEAKER_PORT);
    outb(PIT_SPEAKER_PORT, (uint8_t)(value & ~0x03u));

    outb(PIT_COMMAND, 0xB0);
    outb(PIT_CHANNEL2, (uint8_t)(ticks & 0xFF));
    outb(PIT_CHANNEL2, (uint8_t)((ticks >> 8) & 0xFF));

    value = inb(PIT_SPEAKER_PORT);
    outb(PIT_SPEAKER_PORT, (uint8_t)((value & ~0x02u) | 0x01u));

    for (uint32_t spin = 0; spin < 10000000u; ++spin) {
        if ((inb(PIT_SPEAKER_PORT) & 0x20u) != 0) {
            break;
        }
        __asm__ volatile("pause" : : : "memory");
    }

    value = inb(PIT_SPEAKER_PORT);
    outb(PIT_SPEAKER_PORT, (uint8_t)(value & ~0x01u));
}

static int apic_base_enable(uint64_t *base_out)
{
    uint64_t value = rdmsr((uint32_t)MSR_IA32_APIC_BASE);
    uint64_t base;

    if ((value & APIC_BASE_ENABLE) == 0) {
        wrmsr((uint32_t)MSR_IA32_APIC_BASE, value | APIC_BASE_ENABLE);
        value = rdmsr((uint32_t)MSR_IA32_APIC_BASE);
    }
    if ((value & APIC_BASE_ENABLE) == 0) {
        return -1;
    }

    base = value & APIC_BASE_ADDR_MASK;
    if (base == 0) {
        base = APIC_DEFAULT_BASE;
    }
    if (base == 0xFFFFFFFFULL) {
        return -1;
    }

    *base_out = base;
    return 0;
}

static uint32_t lapic_current_id(uint64_t base)
{
    return lapic_read(base, APIC_REG_ID) >> 24;
}

static int lapic_init_current(uint64_t *base_out, uint32_t *id_out,
                              uint32_t *version_out)
{
    uint64_t base;
    uint32_t id;
    uint32_t version;

    if (apic_base_enable(&base) != 0) {
        return -1;
    }

    lapic_write(base, APIC_REG_TPR, 0);
    lapic_write(base, APIC_REG_SVR, APIC_SVR_ENABLE | 0xFFu);

    id = lapic_current_id(base);
    version = lapic_read(base, APIC_REG_VERSION) & 0xFFu;
    if (version == 0 || version == 0xFFu) {
        return -1;
    }

    *base_out = base;
    *id_out = id;
    *version_out = version;
    return 0;
}

static int send_ipi(uint64_t base, uint32_t destination, uint32_t command)
{
    lapic_write(base, APIC_REG_ICR_HIGH, (destination & 0xFFu) << 24);
    lapic_write(base, APIC_REG_ICR_LOW, command);

    for (uint32_t spin = 0; spin < 1000u; ++spin) {
        if ((lapic_read(base, APIC_REG_ICR_LOW) & APIC_DELIVERY_STATUS) == 0) {
            return 0;
        }
        smp_delay_us(10);
    }

    return -1;
}

static int prepare_trampoline(uint32_t index)
{
    volatile uint64_t *data = (volatile uint64_t *)(uintptr_t)SMP_TRAMP_DATA;
    uint64_t size = (uint64_t)(uintptr_t)(smp_trampoline_end -
                                          smp_trampoline_start);
    uint64_t stack_top;

    if (index >= SMP_MAX_CPUS || size > SMP_TRAMP_MAX_BYTES) {
        return -1;
    }

    memcpy((void *)(uintptr_t)SMP_TRAMP_BASE, smp_trampoline_start, size);

    stack_top = (uint64_t)(uintptr_t)ap_stacks[index] +
                sizeof(ap_stacks[index]);

    data[0] = vmm_kernel_pml4_phys();
    data[1] = stack_top;
    data[2] = (uint64_t)index;
    data[3] = (uint64_t)(uintptr_t)smp_ap_entry;

    return 0;
}

static int start_ap(uint32_t index)
{
    struct smp_cpu *cpu = &cpus[index];

    if (prepare_trampoline(index) != 0) {
        return -1;
    }

    if (send_ipi(lapic_base, cpu->apic_id, APIC_ICR_INIT) != 0) {
        return -1;
    }
    smp_delay_us(10000u);

    if (send_ipi(lapic_base, cpu->apic_id,
                 APIC_ICR_SIPI | SMP_TRAMP_VECTOR) != 0) {
        return -1;
    }
    smp_delay_us(200u);

    for (uint32_t spin = 0; spin < 200u; ++spin) {
        if (__atomic_load_n(&cpu->online, __ATOMIC_ACQUIRE) != 0) {
            return 0;
        }
        smp_delay_us(500u);
    }

    /*
     * An AP may have come online after the final poll above but before the
     * second SIPI.  Re-check immediately before sending so a live AP is not
     * reset back into the trampoline and parked while still counted online.
     */
    if (__atomic_load_n(&cpu->online, __ATOMIC_ACQUIRE) != 0) {
        return 0;
    }

    if (send_ipi(lapic_base, cpu->apic_id,
                 APIC_ICR_SIPI | SMP_TRAMP_VECTOR) != 0) {
        return -1;
    }
    smp_delay_us(200u);

    for (uint32_t spin = 0; spin < 200u; ++spin) {
        if (__atomic_load_n(&cpu->online, __ATOMIC_ACQUIRE) != 0) {
            return 0;
        }
        smp_delay_us(500u);
    }

    return -1;
}

static int smp_add_cpu(uint32_t apic_id)
{
    struct smp_cpu *cpu;
    uint32_t index;

    if (cpu_count >= SMP_MAX_CPUS) {
        return -1;
    }

    index = cpu_count++;
    cpu = &cpus[index];
    memset(cpu, 0, sizeof(*cpu));
    cpu->index = index;
    cpu->apic_id = apic_id;
    cpu->enabled = 1;

    return (int)index;
}

static int smp_madt_checksum_ok(uint64_t table, uint32_t length)
{
    uint8_t sum = 0;

    for (uint32_t index = 0; index < length; ++index) {
        sum = (uint8_t)(sum + read_u8(table + index));
    }

    return sum == 0;
}

static int smp_parse_madt(uint64_t table, uint32_t table_length, int apply,
                          struct smp_madt_info *info)
{
    uint32_t offset;

    if (info == 0) {
        return SMP_MADT_ERR_LENGTH;
    }

    memset(info, 0, sizeof(*info));
    info->lapic_base = lapic_base;

    if (table_length < MADT_HEADER_LENGTH ||
        table_length > ACPI_TABLE_MAX_LENGTH) {
        return SMP_MADT_ERR_LENGTH;
    }
    if (apply != 0 && vmm_identity_range(table, table_length) == 0) {
        return SMP_MADT_ERR_RANGE;
    }
    if (smp_madt_checksum_ok(table, table_length) == 0) {
        return SMP_MADT_ERR_CHECKSUM;
    }

    if (read_u32(table + 36u) != 0) {
        info->lapic_base = read_u32(table + 36u);
    }

    offset = MADT_HEADER_LENGTH;
    while (offset < table_length) {
        uint8_t type;
        uint8_t length;

        if (table_length - offset < 2u) {
            return SMP_MADT_ERR_ENTRY;
        }

        type = read_u8(table + offset);
        length = read_u8(table + offset + 1u);
        if (length < 2u || length > table_length - offset) {
            return SMP_MADT_ERR_ENTRY;
        }

        info->entry_count++;

        if (type == MADT_ENTRY_LAPIC && length >= 8u) {
            uint8_t apic_id = read_u8(table + offset + 3u);
            uint32_t flags = read_u32(table + offset + 4u);

            if ((flags & MADT_ENTRY_ENABLED) != 0) {
                info->enabled_cpus++;
                if (apply != 0) {
                    if (smp_add_cpu(apic_id) < 0) {
                        return SMP_MADT_ERR_TOO_MANY;
                    }
                } else if (info->enabled_cpus > SMP_MAX_CPUS) {
                    return SMP_MADT_ERR_TOO_MANY;
                }
            }
        } else if (type == MADT_ENTRY_X2APIC && length >= 16u) {
            uint32_t apic_id = read_u32(table + offset + 4u);
            uint32_t flags = read_u32(table + offset + 8u);

            if ((flags & MADT_ENTRY_ENABLED) != 0 && apic_id < 256u) {
                info->enabled_cpus++;
                if (apply != 0) {
                    if (smp_add_cpu(apic_id) < 0) {
                        return SMP_MADT_ERR_TOO_MANY;
                    }
                } else if (info->enabled_cpus > SMP_MAX_CPUS) {
                    return SMP_MADT_ERR_TOO_MANY;
                }
            }
        } else if (type == MADT_ENTRY_IOAPIC && length >= 12u) {
            info->ioapic_id = read_u8(table + offset + 2u);
            info->ioapic_address = read_u32(table + offset + 4u);
            info->ioapic_count++;
        } else if (type == MADT_ENTRY_LAPIC_OVERRIDE && length >= 12u) {
            uint64_t override = read_u64(table + offset + 4u);

            if (override != 0) {
                info->lapic_base = override;
            }
        }

        offset += length;
    }

    if (info->enabled_cpus == 0) {
        return SMP_MADT_ERR_NO_CPU;
    }

    return SMP_MADT_OK;
}

static void madt_test_write_u32(uint8_t *address, uint32_t value)
{
    for (uint32_t index = 0; index < 4u; ++index) {
        address[index] = (uint8_t)(value >> (index * 8u));
    }
}

static void madt_test_checksum(uint8_t *table, uint32_t length)
{
    uint8_t sum = 0;

    table[9] = 0;
    for (uint32_t index = 0; index < length; ++index) {
        sum = (uint8_t)(sum + table[index]);
    }
    table[9] = (uint8_t)(0u - (uint32_t)sum);
}

static void madt_test_header(uint8_t *table, uint32_t length)
{
    memset(table, 0, length);
    table[0] = 'A';
    table[1] = 'P';
    table[2] = 'I';
    table[3] = 'C';
    madt_test_write_u32(table + 4u, length);
    table[8] = 2u;
    madt_test_write_u32(table + 36u, (uint32_t)APIC_DEFAULT_BASE);
    madt_test_checksum(table, length);
}

static void madt_test_lapic(uint8_t *entry, uint8_t apic_id, uint32_t flags)
{
    entry[0] = MADT_ENTRY_LAPIC;
    entry[1] = 8u;
    entry[2] = apic_id;
    entry[3] = apic_id;
    madt_test_write_u32(entry + 4u, flags);
}

int smp_selftest(void)
{
    static uint8_t table[256];
    struct smp_madt_info info;
    uint64_t base = (uint64_t)(uintptr_t)table;
    uint32_t length;
    uint32_t count;
    int result;

    length = MADT_HEADER_LENGTH + 8u;
    madt_test_header(table, length);
    madt_test_lapic(table + MADT_HEADER_LENGTH, 0u, MADT_ENTRY_ENABLED);
    madt_test_checksum(table, length);
    result = smp_parse_madt(base, length, 0, &info);
    if (result != SMP_MADT_OK || info.enabled_cpus != 1u ||
        info.entry_count != 1u) {
        return -1;
    }

    if (smp_parse_madt(base, MADT_HEADER_LENGTH - 1u, 0, &info) !=
        SMP_MADT_ERR_LENGTH) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE length_low\n");

    if (smp_parse_madt(base, ACPI_TABLE_MAX_LENGTH + 1u, 0, &info) !=
        SMP_MADT_ERR_LENGTH) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE length_high\n");

    length = MADT_HEADER_LENGTH + 8u;
    madt_test_header(table, length);
    madt_test_lapic(table + MADT_HEADER_LENGTH, 0u, MADT_ENTRY_ENABLED);
    madt_test_checksum(table, length);
    table[9] = (uint8_t)(table[9] ^ 0xA5u);
    if (smp_parse_madt(base, length, 0, &info) != SMP_MADT_ERR_CHECKSUM) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE checksum\n");

    length = MADT_HEADER_LENGTH + 4u;
    madt_test_header(table, length);
    table[MADT_HEADER_LENGTH] = MADT_ENTRY_LAPIC;
    table[MADT_HEADER_LENGTH + 1u] = 8u;
    madt_test_checksum(table, length);
    if (smp_parse_madt(base, length, 0, &info) != SMP_MADT_ERR_ENTRY) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE entry_truncated\n");

    length = MADT_HEADER_LENGTH + 2u;
    madt_test_header(table, length);
    table[MADT_HEADER_LENGTH] = MADT_ENTRY_LAPIC;
    table[MADT_HEADER_LENGTH + 1u] = 1u;
    madt_test_checksum(table, length);
    if (smp_parse_madt(base, length, 0, &info) != SMP_MADT_ERR_ENTRY) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE entry_short\n");

    length = MADT_HEADER_LENGTH + 8u;
    madt_test_header(table, length);
    madt_test_lapic(table + MADT_HEADER_LENGTH, 0u, 0u);
    madt_test_checksum(table, length);
    if (smp_parse_madt(base, length, 0, &info) != SMP_MADT_ERR_NO_CPU) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE no_cpu_entries\n");

    count = SMP_MAX_CPUS + 1u;
    length = MADT_HEADER_LENGTH + count * 8u;
    if (length > sizeof(table)) {
        return -1;
    }
    madt_test_header(table, length);
    for (uint32_t index = 0; index < count; ++index) {
        madt_test_lapic(table + MADT_HEADER_LENGTH + index * 8u,
                        (uint8_t)index, MADT_ENTRY_ENABLED);
    }
    madt_test_checksum(table, length);
    if (smp_parse_madt(base, length, 0, &info) != SMP_MADT_ERR_TOO_MANY) {
        return -1;
    }
    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_CASE cpu_overflow\n");

    serial_puts("RBOS_L1_SMP_MADT_SELFTEST_OK\n");
    return 0;
}

int smp_init(void)
{
    uint64_t madt;
    uint64_t ioapic_address = 0;
    uint32_t ioapic_id = 0;
    uint32_t ioapic_count = 0;
    uint32_t entry_count = 0;
    uint32_t table_length;
    uint32_t bsp_online = 0;
    uint32_t bsp_index = 0;
    uint32_t version = 0;

    smp_ready = 0;
    cpu_count = 0;
    online_count = 0;
    contention_lock.value = 0;
    contention_counter = 0;
    lock_go = 0;
    lock_done = 0;
    smp_job_generation = 0;
    smp_job_done = 0;
    smp_job_fn = 0;
    smp_job_arg = 0;

    for (uint32_t index = 0; index < SMP_MAX_CPUS; ++index) {
        ap_started[index] = 0;
    }

    if (smp_selftest() != 0) {
        serial_puts("RBOS_L1_SMP_FAIL madt_selftest\n");
        return -1;
    }

    if (acpi_ready() == 0) {
        (void)acpi_init();
    }

    madt = acpi_find_table(MADT_SIGNATURE);
    if (madt == 0) {
        serial_puts("RBOS_L1_SMP_ABSENT no_madt\n");
        return 1;
    }

    {
        struct smp_madt_info info;
        int parse_result;

        table_length = read_u32(madt + 4u);
        parse_result = smp_parse_madt(madt, table_length, 1, &info);
        switch (parse_result) {
        case SMP_MADT_OK:
            break;
        case SMP_MADT_ERR_LENGTH:
            serial_puts("RBOS_L1_SMP_FAIL madt_length\n");
            return -1;
        case SMP_MADT_ERR_RANGE:
            serial_puts("RBOS_L1_SMP_FAIL madt_range\n");
            return -1;
        case SMP_MADT_ERR_CHECKSUM:
            serial_puts("RBOS_L1_SMP_FAIL madt_checksum\n");
            return -1;
        case SMP_MADT_ERR_ENTRY:
            serial_puts("RBOS_L1_SMP_FAIL madt_entry\n");
            return -1;
        case SMP_MADT_ERR_NO_CPU:
            serial_puts("RBOS_L1_SMP_FAIL no_cpu_entries\n");
            return -1;
        case SMP_MADT_ERR_TOO_MANY:
            serial_puts("RBOS_L1_SMP_FAIL cpu_overflow CPUS=");
            serial_write_hex(info.enabled_cpus);
            serial_puts(" MAX=");
            serial_write_hex(SMP_MAX_CPUS);
            serial_puts("\n");
            return -1;
        default:
            serial_puts("RBOS_L1_SMP_FAIL madt_unknown\n");
            return -1;
        }

        entry_count = info.entry_count;
        ioapic_count = info.ioapic_count;
        ioapic_id = info.ioapic_id;
        ioapic_address = info.ioapic_address;
        lapic_base = info.lapic_base;
    }

    if (lapic_init_current(&lapic_base, &bsp_apic_id, &version) != 0) {
        serial_puts("RBOS_L1_SMP_FAIL bsp_lapic\n");
        return -1;
    }

    for (uint32_t index = 0; index < cpu_count; ++index) {
        if (cpus[index].apic_id == bsp_apic_id) {
            cpus[index].bsp = 1;
            cpus[index].actual_apic_id = bsp_apic_id;
            cpus[index].apic_version = version;
            cpus[index].online = 1;
            bsp_online = 1;
            bsp_index = index;
            break;
        }
    }

    if (bsp_online == 0) {
        int added = smp_add_cpu(bsp_apic_id);

        if (added < 0) {
            serial_puts("RBOS_L1_SMP_FAIL bsp_full\n");
            return -1;
        }

        bsp_index = (uint32_t)added;
        cpus[bsp_index].bsp = 1;
        cpus[bsp_index].actual_apic_id = bsp_apic_id;
        cpus[bsp_index].apic_version = version;
        cpus[bsp_index].online = 1;
        bsp_online = 1;
    }

    online_count = 1;

    serial_puts("RBOS_L1_SMP_MADT_OK CPUS=");
    serial_write_hex(cpu_count);
    serial_puts(" ENTRIES=");
    serial_write_hex(entry_count);
    serial_puts(" IOAPIC=");
    serial_write_hex(ioapic_count);
    serial_puts(" IOAPIC_ADDR=");
    serial_write_hex(ioapic_address);
    serial_puts(" IOAPIC_ID=");
    serial_write_hex(ioapic_id);
    serial_puts(" LAPIC=");
    serial_write_hex(lapic_base);
    serial_puts("\n");

    serial_puts("RBOS_L1_SMP_BSP_APIC_OK APIC_ID=");
    serial_write_hex(bsp_apic_id);
    serial_puts(" VERSION=");
    serial_write_hex(version);
    serial_puts(" LAPIC=");
    serial_write_hex(lapic_base);
    serial_puts("\n");

    for (uint32_t index = 0; index < cpu_count; ++index) {
        serial_puts("RBOS_L1_SMP_CPU CPU=");
        serial_write_hex(index);
        serial_puts(" APIC_ID=");
        serial_write_hex(cpus[index].apic_id);
        serial_puts(" BSP=");
        serial_write_hex(cpus[index].bsp);
        serial_puts("\n");
    }

    for (uint32_t index = 0; index < cpu_count; ++index) {
        struct smp_cpu *cpu = &cpus[index];

        if (cpu->bsp != 0) {
            continue;
        }

        if (start_ap(index) != 0) {
            cpu->failed = 1;
            serial_puts("RBOS_L1_SMP_FAIL ap_start CPU=");
            serial_write_hex(index);
            serial_puts(" APIC_ID=");
            serial_write_hex(cpu->apic_id);
            serial_puts("\n");
            return -1;
        }
    }

    {
        uint32_t online = __atomic_load_n(&online_count, __ATOMIC_ACQUIRE);

        if (online != cpu_count) {
            serial_puts("RBOS_L1_SMP_FAIL ap_online CPUS=");
            serial_write_hex(cpu_count);
            serial_puts(" ONLINE=");
            serial_write_hex(online);
            serial_puts("\n");
            return -1;
        }

        serial_puts("RBOS_L1_SMP_APIC_OK CPUS=");
        serial_write_hex(cpu_count);
        serial_puts(" ONLINE=");
        serial_write_hex(online);
        serial_puts("\n");
    }

    {
        uint64_t expected = (uint64_t)cpu_count * SMP_LOCK_ITERATIONS;
        uint32_t done = 0;
        uint32_t lock_failed = 0;

        __atomic_store_n(&lock_go, 1u, __ATOMIC_RELEASE);
        smp_lock_worker(bsp_index);

        for (uint32_t spin = 0; spin < 2000u; ++spin) {
            done = __atomic_load_n(&lock_done, __ATOMIC_ACQUIRE);
            if (done == cpu_count) {
                break;
            }
            smp_delay_us(500u);
        }

        if (done != cpu_count ||
            contention_counter != expected ||
            contention_lock.value != 0) {
            lock_failed = 1;
        }

        for (uint32_t index = 0; index < cpu_count; ++index) {
            if (cpus[index].lock.value != 0 ||
                cpus[index].lock_uses == 0) {
                lock_failed = 1;
            }
        }

        if (lock_failed != 0) {
            serial_puts("RBOS_L1_SMP_FAIL spinlock DONE=");
            serial_write_hex(done);
            serial_puts(" TOTAL=");
            serial_write_hex(contention_counter);
            serial_puts(" EXPECTED=");
            serial_write_hex(expected);
            serial_puts("\n");
            return -1;
        }

        serial_puts("RBOS_L1_SMP_SPINLOCK_OK CPUS=");
        serial_write_hex(cpu_count);
        serial_puts(" ITER=");
        serial_write_hex(SMP_LOCK_ITERATIONS);
        serial_puts(" TOTAL=");
        serial_write_hex(contention_counter);
        serial_puts(" EXPECTED=");
        serial_write_hex(expected);
        serial_puts("\n");

        serial_puts("RBOS_L1_SMP_PCPU_LOCK_OK CPUS=");
        serial_write_hex(cpu_count);
        serial_puts(" LOCKS=");
        serial_write_hex(cpu_count);
        serial_puts("\n");
    }

    {
        uint32_t sent = 0;
        uint64_t received = 0;
        int failed = 0;

        for (uint32_t index = 0; index < cpu_count; ++index) {
            struct smp_cpu *cpu = &cpus[index];

            if (cpu->bsp != 0) {
                continue;
            }

            if (send_ipi(lapic_base, cpu->apic_id,
                         APIC_ICR_FIXED | SMP_IPI_VECTOR) != 0) {
                failed = 1;
                break;
            }
            sent++;

            for (uint32_t spin = 0; spin < 200u; ++spin) {
                if (__atomic_load_n(&cpu->ipi_count, __ATOMIC_ACQUIRE) != 0) {
                    break;
                }
                smp_delay_us(500u);
            }

            if (__atomic_load_n(&cpu->ipi_count, __ATOMIC_ACQUIRE) == 0) {
                failed = 1;
                break;
            }
        }

        if (failed != 0) {
            serial_puts("RBOS_L1_SMP_FAIL ipi_delivery SENT=");
            serial_write_hex(sent);
            serial_puts("\n");
            return -1;
        }

        for (uint32_t index = 0; index < cpu_count; ++index) {
            received += __atomic_load_n(&cpus[index].ipi_count,
                                        __ATOMIC_ACQUIRE);
        }

        serial_puts("RBOS_L1_SMP_IPI_OK SENT=");
        serial_write_hex(sent);
        serial_puts(" RECEIVED=");
        serial_write_hex(received);
        serial_puts(" EXPECTED=");
        serial_write_hex(cpu_count - 1u);
        serial_puts("\n");
    }

    {
        uint32_t ticking = 0;
        uint32_t expected = cpu_count > 1u ? cpu_count - 1u : 0u;

        for (uint32_t index = 0; index < cpu_count; ++index) {
            struct smp_cpu *cpu = &cpus[index];

            if (cpu->bsp != 0) {
                continue;
            }

            for (uint32_t spin = 0; spin < SMP_TIMER_WAIT_ROUNDS; ++spin) {
                if (__atomic_load_n(&cpu->timer_ticks,
                                    __ATOMIC_ACQUIRE) != 0) {
                    break;
                }
                smp_delay_us(SMP_TIMER_WAIT_STEP_US);
            }

            if (__atomic_load_n(&cpu->timer_ticks,
                                __ATOMIC_ACQUIRE) != 0) {
                ticking++;
            }
        }

        if (ticking != expected) {
            serial_puts("RBOS_L1_SMP_FAIL ap_timer TICKING=");
            serial_write_hex(ticking);
            serial_puts(" EXPECTED=");
            serial_write_hex(expected);
            serial_puts("\n");
            return -1;
        }

        serial_puts("RBOS_L1_SMP_AP_TIMER_OK CPUS=");
        serial_write_hex(cpu_count);
        serial_puts(" TICKING=");
        serial_write_hex(ticking);
        serial_puts("\n");

        /*
         * Timers stay periodic on the APs; every tick re-enters the local
         * APIC handler and re-exercises that CPU's private spinlock.
         */
    }

    smp_ready = 1;
    serial_puts("RBOS_L1_SMP_BOOT_OK CPUS=");
    serial_write_hex(cpu_count);
    serial_puts(" ONLINE=");
    serial_write_hex(__atomic_load_n(&online_count, __ATOMIC_ACQUIRE));
    serial_puts("\n");

    return 0;
}

int smp_run_concurrent(void (*fn)(void *), void *arg)
{
    uint32_t expected = 0;
    uint32_t done = 0;
    int send_failed = 0;

    if (fn == 0) {
        return -1;
    }
    if (smp_ready == 0 || cpu_count == 0) {
        fn(arg);
        return 0;
    }

    for (uint32_t index = 0; index < cpu_count; ++index) {
        if (cpus[index].bsp == 0 && cpus[index].online != 0) {
            expected++;
        }
    }
    if (expected == 0) {
        fn(arg);
        return 0;
    }

    __atomic_store_n(&smp_job_done, 0u, __ATOMIC_RELEASE);
    smp_job_fn = fn;
    smp_job_arg = arg;
    if (__atomic_add_fetch(&smp_job_generation, 1u, __ATOMIC_ACQ_REL) == 0u) {
        __atomic_add_fetch(&smp_job_generation, 1u, __ATOMIC_ACQ_REL);
    }
    __asm__ volatile("" : : : "memory");

    for (uint32_t index = 0; index < cpu_count; ++index) {
        if (cpus[index].bsp != 0 || cpus[index].online == 0) {
            continue;
        }
        if (send_ipi(lapic_base, cpus[index].apic_id,
                     APIC_ICR_FIXED | SMP_IPI_VECTOR) != 0) {
            send_failed = 1;
        }
    }

    fn(arg);

    for (uint32_t spin = 0; spin < 4000u; ++spin) {
        done = __atomic_load_n(&smp_job_done, __ATOMIC_ACQUIRE);
        if (done == expected) {
            break;
        }
        smp_delay_us(500u);
    }
    done = __atomic_load_n(&smp_job_done, __ATOMIC_ACQUIRE);
    if (send_failed != 0 || done != expected) {
        return -1;
    }
    return 0;
}

uint32_t smp_cpu_count(void)
{
    return cpu_count;
}

uint32_t smp_online_cpus(void)
{
    return __atomic_load_n(&online_count, __ATOMIC_ACQUIRE);
}

const struct smp_cpu *smp_get_cpu(uint32_t index)
{
    if (index >= cpu_count || smp_ready == 0) {
        return 0;
    }

    return &cpus[index];
}

void smp_handle_ipi(void)
{
    uint32_t id = lapic_current_id(lapic_base);
    uint32_t index = smp_index_for_apic(id);

    if (index < cpu_count) {
        uint64_t flags = smp_spin_lock_irqsave(&cpus[index].lock);
        __atomic_add_fetch(&cpus[index].ipi_count, 1, __ATOMIC_RELAXED);
        smp_spin_unlock_irqrestore(&cpus[index].lock, flags);

    }

    lapic_write(lapic_base, APIC_REG_EOI, 0);
}

void smp_handle_ap_timer(void)
{
    uint32_t id = lapic_current_id(lapic_base);
    uint32_t index = smp_index_for_apic(id);

    if (index < cpu_count) {
        uint64_t flags = smp_spin_lock_irqsave(&cpus[index].lock);
        __atomic_add_fetch(&cpus[index].timer_ticks, 1, __ATOMIC_RELAXED);
        smp_spin_unlock_irqrestore(&cpus[index].lock, flags);
    }

    lapic_write(lapic_base, APIC_REG_EOI, 0);
}

void smp_ap_entry(uint64_t index)
{
    uint32_t cpu_index = (uint32_t)index;
    uint64_t base;
    uint32_t id;
    uint32_t version;

    if (cpu_index >= SMP_MAX_CPUS ||
        __atomic_exchange_n(&ap_started[cpu_index], 1u,
                            __ATOMIC_ACQ_REL) != 0) {
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    gdt_ap_load();
    idt_load();

    if (cpu_index >= cpu_count ||
        lapic_init_current(&base, &id, &version) != 0) {
        if (cpu_index < SMP_MAX_CPUS) {
            cpus[cpu_index].failed = 1;
        }
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    cpus[cpu_index].actual_apic_id = id;
    cpus[cpu_index].apic_version = version;

    serial_lock();
    serial_puts("RBOS_L1_SMP_AP_ONLINE CPU=");
    serial_write_hex(cpu_index);
    serial_puts(" APIC_ID=");
    serial_write_hex(id);
    serial_puts(" VERSION=");
    serial_write_hex(version);
    serial_puts("\n");
    serial_unlock();

    __atomic_store_n(&cpus[cpu_index].online, 1u, __ATOMIC_RELEASE);
    __atomic_add_fetch(&online_count, 1u, __ATOMIC_SEQ_CST);

    while (__atomic_load_n(&lock_go, __ATOMIC_ACQUIRE) == 0) {
        __asm__ volatile("pause" : : : "memory");
    }
    smp_lock_worker(cpu_index);

    smp_start_ap_timer(base);

    {
        uint32_t last_generation = 0;

        for (;;) {
            uint32_t generation;

            __asm__ volatile("cli" : : : "memory");
            generation = __atomic_load_n(&smp_job_generation,
                                         __ATOMIC_ACQUIRE);
            if (generation != last_generation) {
                void (*fn)(void *) = smp_job_fn;
                void *arg = smp_job_arg;

                last_generation = generation;
                if (fn != 0) {
                    fn(arg);
                }
                __atomic_add_fetch(&smp_job_done, 1u, __ATOMIC_ACQ_REL);
                continue;
            }
            __asm__ volatile("sti; hlt" : : : "memory");
        }
    }
}
