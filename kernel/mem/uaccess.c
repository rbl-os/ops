#include "uaccess.h"

#include "memutil.h"
#include "mmap.h"
#include "serial.h"

#define UACCESS_CR4_SMAP (1ULL << 21)
#define UACCESS_CPUID_SMAP (1U << 20)
#define UACCESS_RFLAGS_AC (1ULL << 18)
#define UACCESS_FAULT_PRESENT (1ULL << 0)
#define UACCESS_FAULT_USER (1ULL << 2)
#define UACCESS_FRAME_RIP 2U
#define UACCESS_FRAME_CS 3U
#define UACCESS_KERNEL_CS 0x08U

extern void uaccess_smap_probe(uint64_t addr);
extern char uaccess_smap_probe_resume[];

static struct uaccess_stats stats;
static int smap_supported;
static int smap_active;
static volatile uint32_t probe_armed;
static volatile uint64_t probe_addr;
static volatile uint32_t probe_hits;
static volatile uint64_t probe_error;

static int detect_smap(void)
{
    uint32_t eax;
    uint32_t ebx;
    uint32_t ecx;
    uint32_t edx;

    __asm__ volatile("cpuid"
                     : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx)
                     : "a"(0U), "c"(0));
    if (eax < 7U) {
        return 0;
    }

    __asm__ volatile("cpuid"
                     : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx)
                     : "a"(7U), "c"(0));
    return (ebx & UACCESS_CPUID_SMAP) != 0;
}

static uint64_t read_cr4(void)
{
    uint64_t value;

    __asm__ volatile("mov %%cr4, %0" : "=r"(value) : : "memory");
    return value;
}

static void write_cr4(uint64_t value)
{
    __asm__ volatile("mov %0, %%cr4" : : "r"(value) : "memory");
}

uint64_t uaccess_user_enter(void)
{
    uint64_t flags;

    __asm__ volatile("pushfq; popq %0" : "=r"(flags) : : "memory");
    if (smap_active != 0 && (flags & UACCESS_RFLAGS_AC) == 0) {
        __asm__ volatile("stac" : : : "memory");
    }

    return flags;
}

void uaccess_user_leave(uint64_t flags)
{
    __asm__ volatile("pushq %0; popfq" : : "r"(flags) : "memory", "cc");
}

int uaccess_init(void)
{
    memset(&stats, 0, sizeof(stats));
    smap_supported = detect_smap();
    smap_active = 0;
    probe_armed = 0;
    probe_addr = 0;
    probe_hits = 0;
    probe_error = 0;
    return 0;
}

int uaccess_smap_supported(void)
{
    return smap_supported;
}

int uaccess_smap_enabled(void)
{
    return smap_active;
}

int uaccess_smap_enable(void)
{
    uint64_t cr4;

    if (smap_supported == 0) {
        return -1;
    }

    cr4 = read_cr4();
    write_cr4(cr4 | UACCESS_CR4_SMAP);
    smap_active = 1;
    return 0;
}

int uaccess_smap_disable(void)
{
    uint64_t cr4;

    if (smap_active == 0) {
        return 0;
    }

    __asm__ volatile("clac" : : : "memory");
    cr4 = read_cr4();
    write_cr4(cr4 & ~UACCESS_CR4_SMAP);
    smap_active = 0;
    return 0;
}

int uaccess_smap_verify(void)
{
    return (read_cr4() & UACCESS_CR4_SMAP) != 0 ? 1 : 0;
}

int copy_from_user(void *dst, const void *user_src, size_t length)
{
    uint64_t lock_flags;
    uint64_t user_flags;

    if (length == 0) {
        return 0;
    }
    if (dst == 0 || user_src == 0) {
        stats.rejected++;
        return -1;
    }
    if (mmap_user_range_lock(0, (void *)(uintptr_t)user_src, length, 0, 1,
                             &lock_flags) != 0) {
        stats.rejected++;
        return -1;
    }

    user_flags = uaccess_user_enter();
    memcpy(dst, user_src, length);
    uaccess_user_leave(user_flags);
    mmap_user_range_unlock(lock_flags);
    stats.copy_from++;
    return 0;
}

int copy_to_user(void *user_dst, const void *src, size_t length)
{
    uint64_t lock_flags;
    uint64_t user_flags;

    if (length == 0) {
        return 0;
    }
    if (src == 0 || user_dst == 0) {
        stats.rejected++;
        return -1;
    }
    if (mmap_user_range_lock(0, user_dst, length, 1, 1, &lock_flags) != 0) {
        stats.rejected++;
        return -1;
    }

    user_flags = uaccess_user_enter();
    memcpy(user_dst, src, length);
    uaccess_user_leave(user_flags);
    mmap_user_range_unlock(lock_flags);
    stats.copy_to++;
    return 0;
}

int uaccess_probe_recover(uint64_t *frame, uint64_t addr, uint64_t error_code)
{
    uint64_t probe_start = (uint64_t)(uintptr_t)uaccess_smap_probe;
    uint64_t probe_end = (uint64_t)(uintptr_t)uaccess_smap_probe_resume;
    uint64_t rip;
    int valid;

    if (probe_armed == 0 || frame == 0) {
        return -1;
    }

    rip = frame[UACCESS_FRAME_RIP];
    valid = (addr == probe_addr) && (rip >= probe_start) &&
            (rip < probe_end) &&
            (frame[UACCESS_FRAME_CS] == UACCESS_KERNEL_CS) &&
            (smap_active != 0) &&
            ((error_code & UACCESS_FAULT_PRESENT) != 0) &&
            ((error_code & UACCESS_FAULT_USER) == 0);

    probe_armed = 0;
    if (valid == 0) {
        return -1;
    }

    probe_hits++;
    probe_error = error_code;
    frame[UACCESS_FRAME_RIP] = probe_end;
    return 0;
}

const struct uaccess_stats *uaccess_get_stats(void)
{
    return &stats;
}

static int uaccess_fail(const char *stage)
{
    serial_puts("RBOS_L2_VMGUARD_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    return -1;
}

int uaccess_selftest(void)
{
    struct mmap_space *space;
    uint8_t *page;
    uint64_t value = 0x1122334455667788ULL;
    uint64_t value2 = 0x8877665544332211ULL;
    uint64_t observed = 0;

    space = mmap_space_create();
    if (space == 0) {
        return uaccess_fail("smap_space");
    }
    if (mmap_set_current_space(space) != 0) {
        return uaccess_fail("smap_bind");
    }

    page = (uint8_t *)mmap_anon(space, MMAP_PAGE_SIZE,
                                MMAP_PROT_READ | MMAP_PROT_WRITE |
                                    MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (page == 0) {
        return uaccess_fail("smap_map");
    }

    if (copy_to_user(page, &value, sizeof(value)) != 0 ||
        copy_from_user(&observed, page, sizeof(observed)) != 0 ||
        observed != value) {
        return uaccess_fail("smap_roundtrip");
    }
    if (copy_to_user(0, &value, sizeof(value)) == 0 ||
        copy_from_user(&observed, 0, sizeof(observed)) == 0) {
        return uaccess_fail("smap_null");
    }

    serial_puts("RBOS_L2_VMGUARD_COPY_OK\n");

    if (smap_supported == 0) {
        serial_puts("RBOS_L2_VMGUARD_SMAP_TEST_OK ACTIVE=0\n");
    } else {
        int was_active = smap_active;

        if (uaccess_smap_enable() != 0) {
            return uaccess_fail("smap_enable");
        }

        if (copy_to_user(page + 8, &value2, sizeof(value2)) != 0 ||
            copy_from_user(&observed, page + 8, sizeof(observed)) != 0 ||
            observed != value2) {
            (void)uaccess_smap_disable();
            if (was_active != 0) {
                (void)uaccess_smap_enable();
            }
            return uaccess_fail("smap_copy_active");
        }

        probe_addr = (uint64_t)(uintptr_t)page;
        probe_hits = 0;
        probe_error = 0;
        probe_armed = 1;
        uaccess_smap_probe((uint64_t)(uintptr_t)page);
        probe_armed = 0;

        if (probe_hits != 1U ||
            (probe_error & UACCESS_FAULT_PRESENT) == 0) {
            (void)uaccess_smap_disable();
            if (was_active != 0) {
                (void)uaccess_smap_enable();
            }
            return uaccess_fail("smap_probe");
        }
        stats.smap_probes++;

        serial_puts("RBOS_L2_VMGUARD_SMAP_TEST_OK ACTIVE=1 HITS=1\n");

        if (was_active != 0) {
            (void)uaccess_smap_enable();
        } else {
            (void)uaccess_smap_disable();
        }
    }

    if (mmap_space_destroy(space) != 0) {
        return uaccess_fail("smap_destroy");
    }

    return 0;
}
