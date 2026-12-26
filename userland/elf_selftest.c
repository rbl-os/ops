#include "elf_selftest.h"

#include "elf.h"
#include "memutil.h"
#include "pmm.h"
#include "serial.h"
#include "uaccess.h"
#include "ulib.h"
#include "vfs.h"
#include "vmm.h"

#define ELF_PAYLOAD_PATH "/initrd/bin/hello.elf"
#define ELF_PAYLOAD_CAPACITY 16384u
#define ELF_PAYLOAD_MAGIC 0x52424F53u

#define ELF_TEST_IMAGE_CAPACITY 16384u
#define ELF_TEST_IMAGE_LENGTH 0x1200u
#define ELF_TEST_TEXT_OFFSET 0x1000u
#define ELF_TEST_TEXT_SIZE 0x10u

#define ELF_TEST_REJECT_PATH "/tmp/elf_reject.bin"
#define ELF_TEST_EMPTY_PATH "/tmp/elf_empty.bin"
#define ELF_TEST_MISSING_PATH "/tmp/elf_missing.bin"

#define ELF_TEST_BASE 0x0000005000000000ULL
#define ELF_TEST_STACK_TOP 0x0000004000000000ULL

#define ELF_PF_X 1u
#define ELF_PF_W 2u
#define ELF_PF_R 4u

#define OFF_E_TYPE 16u
#define OFF_E_MACHINE 18u
#define OFF_E_VERSION 20u
#define OFF_E_ENTRY 24u
#define OFF_E_PHOFF 32u
#define OFF_E_EHSIZE 52u
#define OFF_E_PHENTSIZE 54u
#define OFF_E_PHNUM 56u
#define PHDR_OFFSET 64u
#define OFF_P0_TYPE (PHDR_OFFSET + 0u)
#define OFF_P0_FLAGS (PHDR_OFFSET + 4u)
#define OFF_P0_OFFSET (PHDR_OFFSET + 8u)
#define OFF_P0_VADDR (PHDR_OFFSET + 16u)
#define OFF_P0_PADDR (PHDR_OFFSET + 24u)
#define OFF_P0_FILESZ (PHDR_OFFSET + 32u)
#define OFF_P0_MEMSZ (PHDR_OFFSET + 40u)
#define OFF_P0_ALIGN (PHDR_OFFSET + 48u)
#define PHDR_SIZE 56u

enum elf_case_kind {
    ELF_CASE_BASELINE = 0,
    ELF_CASE_MANY_LOADS = 1,
    ELF_CASE_WRAPPED_HIGH = 2,
    ELF_CASE_RX_RW = 3,
    ELF_CASE_ENTRY_GAP = 4
};

struct elf_patch {
    uint32_t offset;
    uint64_t value;
    uint8_t width;
};

struct elf_reject_case {
    const char *name;
    uint8_t kind;
    uint32_t length;
    uint8_t patch_count;
    struct elf_patch patches[6];
};

static uint8_t elf_payload_image[ELF_PAYLOAD_CAPACITY];
static uint8_t elf_test_image[ELF_TEST_IMAGE_CAPACITY];
static uint8_t elf_exec_buffer[ELF64_EXEC_IMAGE_CAPACITY];
static uint8_t elf_edge_exec_buffer[ELF64_EXEC_IMAGE_CAPACITY];
static char elf_long_text[6000];
static char elf_edge_arg_a[2017];
static char elf_edge_arg_b[2016];

static const char *const elf_argv[] = {
    "hello.elf",
    "alpha",
    "beta",
    0
};

static const char *const elf_envp[] = {
    "RBOS=sovereign",
    "PHASE=rbos-024",
    "TERM=serial",
    0
};

static const char *const elf_no_vector[] = { 0 };

static const struct elf_reject_case elf_reject_cases[] = {
    { "short-header", ELF_CASE_BASELINE, 8u, 0u, { { 0u, 0u, 0u } } },
    { "bad-magic", ELF_CASE_BASELINE, 0u, 1u, { { 0u, 0u, 1u } } },
    { "bad-class", ELF_CASE_BASELINE, 0u, 1u, { { 4u, 1u, 1u } } },
    { "bad-data", ELF_CASE_BASELINE, 0u, 1u, { { 5u, 2u, 1u } } },
    { "bad-ident-version", ELF_CASE_BASELINE, 0u, 1u,
      { { 6u, 0u, 1u } } },
    { "bad-type", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_TYPE, 1u, 2u } } },
    { "bad-machine", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_MACHINE, 3u, 2u } } },
    { "bad-version", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_VERSION, 2u, 4u } } },
    { "bad-ehsize", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_EHSIZE, 0u, 2u } } },
    { "bad-phentsize", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_PHENTSIZE, 0u, 2u } } },
    { "phnum-zero", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_PHNUM, 0u, 2u } } },
    { "phnum-too-many", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_PHNUM, 33u, 2u } } },
    { "phoff-out-of-file", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_PHOFF, 0x11F8u, 8u } } },
    { "no-pt-load", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_P0_TYPE, 0u, 4u } } },
    { "filesz-gt-memsz", ELF_CASE_BASELINE, 0u, 2u,
      { { OFF_P0_FILESZ, 0x20u, 8u }, { OFF_P0_MEMSZ, 0x10u, 8u } } },
    { "segment-filesz-out-of-file", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_OFFSET, 0x11F8u, 8u }, { OFF_P0_FILESZ, 0x20u, 8u },
        { OFF_P0_MEMSZ, 0x40u, 8u } } },
    { "segment-offset-out-of-file", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_P0_OFFSET, 0x1300u, 8u } } },
    { "memsz-zero", ELF_CASE_BASELINE, 0u, 2u,
      { { OFF_P0_FILESZ, 0u, 8u }, { OFF_P0_MEMSZ, 0u, 8u } } },
    { "bad-align", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_P0_ALIGN, 0x1001u, 8u } } },
    { "align-congruence", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_P0_OFFSET, 0x1001u, 8u } } },
    { "entry-below-base", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_ENTRY, ELF_TEST_BASE - 1u, 8u } } },
    { "entry-at-end", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_ENTRY, ELF_TEST_BASE + VMM_PAGE_SIZE, 8u } } },
    { "entry-at-user-limit", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_E_ENTRY, 0x0000800000000000ULL, 8u } } },
    { "vaddr-noncanonical", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_VADDR, 0x0001008000000000ULL, 8u },
        { OFF_P0_PADDR, 0x0001008000000000ULL, 8u },
        { OFF_E_ENTRY, 0x0001008000000000ULL, 8u } } },
    { "vaddr-kernel-half", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_VADDR, 0xFFFF800000000000ULL, 8u },
        { OFF_P0_PADDR, 0xFFFF800000000000ULL, 8u },
        { OFF_E_ENTRY, 0xFFFF800000000000ULL, 8u } } },
    { "vaddr-at-user-limit", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_VADDR, 0x0000800000000000ULL, 8u },
        { OFF_P0_PADDR, 0x0000800000000000ULL, 8u },
        { OFF_E_ENTRY, 0x0000800000000000ULL, 8u } } },
    { "segment-end-over-user-limit", ELF_CASE_BASELINE, 0u, 4u,
      { { OFF_P0_ALIGN, 1u, 8u },
        { OFF_P0_VADDR, 0x00007FFFFFFFFFF0ULL, 8u },
        { OFF_P0_MEMSZ, 0x20u, 8u }, { OFF_P0_FILESZ, 0x10u, 8u } } },
    { "vaddr-memsz-overflow", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_ALIGN, 1u, 8u },
        { OFF_P0_VADDR, 0xFFFFFFFFFFFFFF00ULL, 8u },
        { OFF_P0_MEMSZ, 0x200u, 8u } } },
    { "align-up-overflow", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_ALIGN, 1u, 8u },
        { OFF_P0_VADDR, 0xFFFFFFFFFFFFF800ULL, 8u },
        { OFF_P0_MEMSZ, 0x7FFu, 8u } } },
    { "wrapped-high-load", ELF_CASE_WRAPPED_HIGH, 0u, 0u,
      { { 0u, 0u, 0u } } },
    { "too-many-loads", ELF_CASE_MANY_LOADS, 0u, 0u,
      { { 0u, 0u, 0u } } },
    { "too-many-pages", ELF_CASE_BASELINE, 0u, 2u,
      { { OFF_P0_MEMSZ, 0x401000u, 8u }, { OFF_P0_FILESZ, 0x10u, 8u } } },
    { "entry-in-rw-segment", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_P0_FLAGS, ELF_PF_R | ELF_PF_W, 4u } } },
    { "entry-in-image-gap", ELF_CASE_ENTRY_GAP, 0u, 0u,
      { { 0u, 0u, 0u } } },
    { "shared-rx-rw-page", ELF_CASE_RX_RW, 0u, 2u,
      { { PHDR_OFFSET + PHDR_SIZE + 16u, ELF_TEST_BASE, 8u },
        { PHDR_OFFSET + PHDR_SIZE + 24u, ELF_TEST_BASE, 8u } } },
    { "writable-executable-segment", ELF_CASE_BASELINE, 0u, 1u,
      { { OFF_P0_FLAGS, ELF_PF_R | ELF_PF_W | ELF_PF_X, 4u } } },
    { "low-et-exec-base", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_VADDR, 0x400000u, 8u },
        { OFF_P0_PADDR, 0x400000u, 8u },
        { OFF_E_ENTRY, 0x400000u, 8u } } },
    { "base-below-identity", ELF_CASE_BASELINE, 0u, 3u,
      { { OFF_P0_VADDR, 0xFFFFF000ULL, 8u },
        { OFF_P0_PADDR, 0xFFFFF000ULL, 8u },
        { OFF_E_ENTRY, 0xFFFFF000ULL, 8u } } }
};

static int elf_fail(const char *stage)
{
    serial_puts("RBOS_L4_ELF_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int elf_reject_fail(const char *name, const char *stage)
{
    serial_puts("RBOS_L4_ELF_REJECT_FAIL ");
    serial_puts(name);
    serial_puts(" ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int elf_stack_fail(const char *stage)
{
    serial_puts("RBOS_L4_ELF_STACK_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int elf_perm_fail(const char *stage)
{
    serial_puts("RBOS_L4_ELF_PERM_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int elf_execve_fail(const char *stage)
{
    serial_puts("RBOS_L4_ELF_EXECVE_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static void elf_write_dec(uint64_t value)
{
    char digits[20];
    uint32_t count = 0;

    if (value == 0) {
        serial_putc('0');
        return;
    }
    while (value != 0) {
        digits[count++] = (char)('0' + (value % 10u));
        value /= 10u;
    }
    while (count != 0) {
        serial_putc(digits[--count]);
    }
}

static void elf_store_byte(uint8_t *image, uint32_t offset, uint64_t value)
{
    image[offset] = (uint8_t)value;
}

static void elf_store_u16(uint8_t *image, uint32_t offset, uint64_t value)
{
    image[offset + 0u] = (uint8_t)(value & 0xFFu);
    image[offset + 1u] = (uint8_t)((value >> 8) & 0xFFu);
}

static void elf_store_u32(uint8_t *image, uint32_t offset, uint64_t value)
{
    for (uint32_t index = 0; index < 4u; ++index) {
        image[offset + index] = (uint8_t)((value >> (index * 8u)) & 0xFFu);
    }
}

static void elf_store_u64(uint8_t *image, uint32_t offset, uint64_t value)
{
    for (uint32_t index = 0; index < 8u; ++index) {
        image[offset + index] = (uint8_t)((value >> (index * 8u)) & 0xFFu);
    }
}

static void elf_store_patch(uint8_t *image, const struct elf_patch *patch)
{
    switch (patch->width) {
    case 1u:
        elf_store_byte(image, patch->offset, patch->value);
        break;
    case 2u:
        elf_store_u16(image, patch->offset, patch->value);
        break;
    case 4u:
        elf_store_u32(image, patch->offset, patch->value);
        break;
    default:
        elf_store_u64(image, patch->offset, patch->value);
        break;
    }
}

static void elf_write_ident(uint8_t *image)
{
    image[0] = 0x7Fu;
    image[1] = (uint8_t)'E';
    image[2] = (uint8_t)'L';
    image[3] = (uint8_t)'F';
    image[4] = 2u;
    image[5] = 1u;
    image[6] = 1u;
}

static uint32_t elf_build_baseline(uint8_t *image)
{
    memset(image, 0, ELF_TEST_IMAGE_CAPACITY);
    elf_write_ident(image);
    elf_store_u16(image, OFF_E_TYPE, 2u);
    elf_store_u16(image, OFF_E_MACHINE, 62u);
    elf_store_u32(image, OFF_E_VERSION, 1u);
    elf_store_u64(image, OFF_E_ENTRY, ELF_TEST_BASE);
    elf_store_u64(image, OFF_E_PHOFF, PHDR_OFFSET);
    elf_store_u16(image, OFF_E_EHSIZE, 64u);
    elf_store_u16(image, OFF_E_PHENTSIZE, PHDR_SIZE);
    elf_store_u16(image, OFF_E_PHNUM, 1u);

    elf_store_u32(image, OFF_P0_TYPE, 1u);
    elf_store_u32(image, OFF_P0_FLAGS, ELF_PF_R | ELF_PF_X);
    elf_store_u64(image, OFF_P0_OFFSET, ELF_TEST_TEXT_OFFSET);
    elf_store_u64(image, OFF_P0_VADDR, ELF_TEST_BASE);
    elf_store_u64(image, OFF_P0_PADDR, ELF_TEST_BASE);
    elf_store_u64(image, OFF_P0_FILESZ, ELF_TEST_TEXT_SIZE);
    elf_store_u64(image, OFF_P0_MEMSZ, ELF_TEST_TEXT_SIZE);
    elf_store_u64(image, OFF_P0_ALIGN, VMM_PAGE_SIZE);

    for (uint32_t index = 0; index < ELF_TEST_TEXT_SIZE; ++index) {
        image[ELF_TEST_TEXT_OFFSET + index] = 0x90u;
    }
    return ELF_TEST_IMAGE_LENGTH;
}

static uint32_t elf_build_wrapped_high(uint8_t *image)
{
    uint32_t phdr1 = PHDR_OFFSET + PHDR_SIZE;
    uint32_t length = elf_build_baseline(image);

    elf_store_u16(image, OFF_E_PHNUM, 2u);
    elf_store_u64(image, OFF_P0_OFFSET, ELF_TEST_TEXT_OFFSET);
    elf_store_u64(image, OFF_P0_VADDR, ELF_TEST_BASE);
    elf_store_u64(image, OFF_P0_PADDR, ELF_TEST_BASE);

    elf_store_u32(image, phdr1 + 0u, 1u);
    elf_store_u32(image, phdr1 + 4u, ELF_PF_R | ELF_PF_W);
    elf_store_u64(image, phdr1 + 8u, ELF_TEST_TEXT_OFFSET);
    elf_store_u64(image, phdr1 + 16u, 0xFFFFFFFFFFFFF000ULL);
    elf_store_u64(image, phdr1 + 24u, 0xFFFFFFFFFFFFF000ULL);
    elf_store_u64(image, phdr1 + 32u, ELF_TEST_TEXT_SIZE);
    elf_store_u64(image, phdr1 + 40u, 0x500u);
    elf_store_u64(image, phdr1 + 48u, VMM_PAGE_SIZE);

    return length;
}

static uint32_t elf_build_many_loads(uint8_t *image)
{
    uint32_t length = elf_build_baseline(image);
    uint32_t count = (uint32_t)ELF64_MAX_LOAD_SEGMENTS + 1u;

    elf_store_u16(image, OFF_E_PHNUM, (uint64_t)count);
    for (uint32_t index = 0; index < count; ++index) {
        uint32_t phdr = PHDR_OFFSET + index * PHDR_SIZE;

        elf_store_u32(image, phdr + 0u, 1u);
        elf_store_u32(image, phdr + 4u, ELF_PF_R | ELF_PF_X);
        elf_store_u64(image, phdr + 8u, ELF_TEST_TEXT_OFFSET);
        elf_store_u64(image, phdr + 16u,
                      ELF_TEST_BASE + (uint64_t)index * VMM_PAGE_SIZE);
        elf_store_u64(image, phdr + 24u,
                      ELF_TEST_BASE + (uint64_t)index * VMM_PAGE_SIZE);
        elf_store_u64(image, phdr + 32u, ELF_TEST_TEXT_SIZE);
        elf_store_u64(image, phdr + 40u, ELF_TEST_TEXT_SIZE);
        elf_store_u64(image, phdr + 48u, VMM_PAGE_SIZE);
    }

    return length;
}

static uint32_t elf_build_rx_rw(uint8_t *image)
{
    uint32_t phdr1 = PHDR_OFFSET + PHDR_SIZE;
    uint32_t data_offset = 0x2000u;

    memset(image, 0, ELF_TEST_IMAGE_CAPACITY);
    elf_write_ident(image);
    elf_store_u16(image, OFF_E_TYPE, 2u);
    elf_store_u16(image, OFF_E_MACHINE, 62u);
    elf_store_u32(image, OFF_E_VERSION, 1u);
    elf_store_u64(image, OFF_E_ENTRY, ELF_TEST_BASE);
    elf_store_u64(image, OFF_E_PHOFF, PHDR_OFFSET);
    elf_store_u16(image, OFF_E_EHSIZE, 64u);
    elf_store_u16(image, OFF_E_PHENTSIZE, PHDR_SIZE);
    elf_store_u16(image, OFF_E_PHNUM, 2u);

    elf_store_u32(image, OFF_P0_TYPE, 1u);
    elf_store_u32(image, OFF_P0_FLAGS, ELF_PF_R | ELF_PF_X);
    elf_store_u64(image, OFF_P0_OFFSET, ELF_TEST_TEXT_OFFSET);
    elf_store_u64(image, OFF_P0_VADDR, ELF_TEST_BASE);
    elf_store_u64(image, OFF_P0_PADDR, ELF_TEST_BASE);
    elf_store_u64(image, OFF_P0_FILESZ, 0x100u);
    elf_store_u64(image, OFF_P0_MEMSZ, 0x100u);
    elf_store_u64(image, OFF_P0_ALIGN, VMM_PAGE_SIZE);

    elf_store_u32(image, phdr1 + 0u, 1u);
    elf_store_u32(image, phdr1 + 4u, ELF_PF_R | ELF_PF_W);
    elf_store_u64(image, phdr1 + 8u, data_offset);
    elf_store_u64(image, phdr1 + 16u, ELF_TEST_BASE + VMM_PAGE_SIZE);
    elf_store_u64(image, phdr1 + 24u, ELF_TEST_BASE + VMM_PAGE_SIZE);
    elf_store_u64(image, phdr1 + 32u, 0x100u);
    elf_store_u64(image, phdr1 + 40u, 0x100u);
    elf_store_u64(image, phdr1 + 48u, VMM_PAGE_SIZE);

    for (uint32_t index = 0; index < 0x100u; ++index) {
        image[ELF_TEST_TEXT_OFFSET + index] = 0x90u;
        image[data_offset + index] = 0x42u;
    }
    return data_offset + 0x100u;
}

static uint32_t elf_build_entry_gap(uint8_t *image)
{
    uint32_t phdr1 = PHDR_OFFSET + PHDR_SIZE;
    uint32_t length = elf_build_baseline(image);

    elf_store_u16(image, OFF_E_PHNUM, 2u);
    elf_store_u64(image, OFF_P0_FILESZ, 0x100u);
    elf_store_u64(image, OFF_P0_MEMSZ, 0x100u);

    elf_store_u32(image, phdr1 + 0u, 1u);
    elf_store_u32(image, phdr1 + 4u, ELF_PF_R | ELF_PF_W);
    elf_store_u64(image, phdr1 + 8u, ELF_TEST_TEXT_OFFSET);
    elf_store_u64(image, phdr1 + 16u, ELF_TEST_BASE + 0x2000u);
    elf_store_u64(image, phdr1 + 24u, ELF_TEST_BASE + 0x2000u);
    elf_store_u64(image, phdr1 + 32u, 0x10u);
    elf_store_u64(image, phdr1 + 40u, 0x10u);
    elf_store_u64(image, phdr1 + 48u, VMM_PAGE_SIZE);

    elf_store_u64(image, OFF_E_ENTRY, ELF_TEST_BASE + 0x1000u);
    return length;
}

static uint32_t elf_build_baseline_at(uint8_t *image, uint64_t base,
                                      uint64_t entry)
{
    uint32_t length = elf_build_baseline(image);

    elf_store_u64(image, OFF_E_ENTRY, entry);
    elf_store_u64(image, OFF_P0_VADDR, base);
    elf_store_u64(image, OFF_P0_PADDR, base);
    return length;
}

static uint32_t elf_apply_case(const struct elf_reject_case *test,
                               uint8_t *image)
{
    uint32_t length;

    if (test->kind == ELF_CASE_MANY_LOADS) {
        length = elf_build_many_loads(image);
    } else if (test->kind == ELF_CASE_WRAPPED_HIGH) {
        length = elf_build_wrapped_high(image);
    } else if (test->kind == ELF_CASE_RX_RW) {
        length = elf_build_rx_rw(image);
    } else if (test->kind == ELF_CASE_ENTRY_GAP) {
        length = elf_build_entry_gap(image);
    } else {
        length = elf_build_baseline(image);
    }

    for (uint32_t index = 0; index < test->patch_count; ++index) {
        elf_store_patch(image, &test->patches[index]);
    }
    if (test->length != 0u) {
        length = test->length;
    }
    return length;
}

static int elf_process_is_zero(const struct elf64_process *process)
{
    const uint8_t *bytes = (const uint8_t *)process;

    for (uint32_t index = 0; index < sizeof(*process); ++index) {
        if (bytes[index] != 0u) {
            return 0;
        }
    }
    return 1;
}

static void elf_process_poison(struct elf64_process *process)
{
    memset(process, 0xA5, sizeof(*process));
}

static void elf_process_prepare(struct elf64_process *process, uint64_t top)
{
    memset(process, 0, sizeof(*process));
    process->base = top;
}

static uint64_t elf_string_length(const char *text)
{
    uint64_t length = 0;

    while (text[length] != '\0') {
        ++length;
    }
    return length;
}

static int elf_expect_reject(const struct elf_reject_case *test,
                             uint32_t *out_count)
{
    struct elf64_image parsed;
    struct elf64_process process;
    uint32_t length = elf_apply_case(test, elf_test_image);

    if (elf64_parse(elf_test_image, length, &parsed) == 0) {
        return elf_reject_fail(test->name, "parse");
    }

    if (vfs_write_file(ul_vfs(), ELF_TEST_REJECT_PATH, elf_test_image,
                       length) != 0) {
        return elf_reject_fail(test->name, "write");
    }

    elf_process_poison(&process);
    if (elf64_execve(ul_vfs(), ELF_TEST_REJECT_PATH, elf_no_vector,
                     elf_no_vector, &process) == 0) {
        return elf_reject_fail(test->name, "execve");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_reject_fail(test->name, "stale-out");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_reject_fail(test->name, "unload");
    }

    ++(*out_count);
    return 0;
}

static int elf_run_reject_cases(void)
{
    uint32_t count = 0;
    uint32_t expected =
        (uint32_t)(sizeof(elf_reject_cases) / sizeof(elf_reject_cases[0]));

    for (uint32_t index = 0; index < expected; ++index) {
        if (elf_expect_reject(&elf_reject_cases[index], &count) != 0) {
            return -1;
        }
    }
    if (count != expected) {
        return elf_reject_fail("count", "mismatch");
    }

    serial_puts("RBOS_L4_ELF_REJECT_OK COUNT=");
    elf_write_dec((uint64_t)count);
    serial_puts("\n");
    return 0;
}

static int elf_load_reject_test(void)
{
    struct elf64_image parsed;
    struct elf64_process process;
    uint64_t free_before;
    uint64_t free_after;
    uint32_t length = elf_build_baseline(elf_test_image);

    if (elf64_parse(elf_test_image, length, &parsed) != 0) {
        return elf_fail("load-reject-parse");
    }

    parsed.loads[0].vaddr = parsed.end;
    elf_process_poison(&process);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) == 0) {
        return elf_fail("load-reject-vaddr");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_fail("load-reject-stale");
    }
    if (elf64_unload_process(&process) != 0 ||
        elf64_unload_process(&process) != 0) {
        return elf_fail("load-reject-unload");
    }
    free_before = pmm_free_frames();

    if (elf64_parse(elf_test_image, length, &parsed) != 0) {
        return elf_fail("load-reject-parse2");
    }
    /*
     * vaddr is still inside [base,end) but the file payload now crosses the
     * end of the mapped image, so the defensive copy guard must reject it.
     */
    parsed.loads[0].vaddr = parsed.base + parsed.size - 8u;
    elf_process_poison(&process);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) == 0) {
        return elf_fail("load-reject-filesz");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_fail("load-reject-stale2");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_fail("load-reject-unload2");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("load-reject-reclaim");
    }

    serial_puts("RBOS_L4_ELF_LOAD_REJECT_OK\n");
    return 0;
}

static int elf_stack_edge_test(void)
{
    struct elf64_process process;
    const char *exact_argv[ELF64_MAX_ARGS + 1u];
    const char *over_argv[ELF64_MAX_ARGS + 2u];
    const char *exact_envp[ELF64_MAX_ENVS + 1u];
    const char *over_envp[ELF64_MAX_ENVS + 2u];
    const char *big_argv[ELF64_MAX_ARGS + 1u];
    const char *long_argv[] = { elf_long_text, elf_long_text, 0 };
    const char *empty_argv[] = { "", "", 0 };
    const char *small_argv[] = { "x", 0 };
    uint64_t headroom =
        (uint64_t)ELF64_MIN_STACK_HEADROOM_PAGES * VMM_PAGE_SIZE;
    uint64_t free_before;
    uint64_t free_after;

    for (uint32_t index = 0; index < sizeof(elf_long_text) - 1u; ++index) {
        elf_long_text[index] = 'L';
    }
    elf_long_text[sizeof(elf_long_text) - 1u] = '\0';

    for (uint32_t index = 0; index < ELF64_MAX_ARGS; ++index) {
        exact_argv[index] = "a";
        big_argv[index] = elf_long_text;
    }
    exact_argv[ELF64_MAX_ARGS] = 0;
    big_argv[ELF64_MAX_ARGS] = 0;

    for (uint32_t index = 0; index <= ELF64_MAX_ARGS; ++index) {
        over_argv[index] = "a";
    }
    over_argv[ELF64_MAX_ARGS + 1u] = 0;

    for (uint32_t index = 0; index < ELF64_MAX_ENVS; ++index) {
        exact_envp[index] = "b";
    }
    exact_envp[ELF64_MAX_ENVS] = 0;

    for (uint32_t index = 0; index <= ELF64_MAX_ENVS; ++index) {
        over_envp[index] = "b";
    }
    over_envp[ELF64_MAX_ENVS + 1u] = 0;

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, 0, 0) != 0) {
        return elf_stack_fail("null-warmup");
    }
    if (process.stack.argc != 0u || process.stack.envc != 0u) {
        return elf_stack_fail("null-count");
    }
    if (elf64_unload_process(&process) != 0 ||
        elf64_unload_process(&process) != 0) {
        return elf_stack_fail("null-unload");
    }
    free_before = pmm_free_frames();

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, 0, 0) != 0) {
        return elf_stack_fail("null");
    }
    if (process.stack.argc != 0u || process.stack.envc != 0u) {
        return elf_stack_fail("null-count2");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("null-unload2");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, empty_argv, 0) != 0) {
        return elf_stack_fail("empty");
    }
    {
        const uint64_t *sp =
            (const uint64_t *)(uintptr_t)process.stack.initial_rsp;

        if (process.stack.argc != 2u || sp[0] != 2u || sp[3] != 0u ||
            sp[4] != 0u ||
            *(const char *)(uintptr_t)sp[1] != '\0' ||
            *(const char *)(uintptr_t)sp[2] != '\0') {
            return elf_stack_fail("empty-layout");
        }
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("empty-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, long_argv, 0) != 0) {
        return elf_stack_fail("long");
    }
    if (process.stack.argc != 2u || process.stack.pages < 2u) {
        return elf_stack_fail("long-pages");
    }
    if (process.stack.initial_rsp < process.stack.base + headroom) {
        return elf_stack_fail("long-headroom");
    }
    {
        const uint64_t *sp =
            (const uint64_t *)(uintptr_t)process.stack.initial_rsp;

        if (elf_string_length((const char *)(uintptr_t)sp[1]) !=
                sizeof(elf_long_text) - 1u ||
            elf_string_length((const char *)(uintptr_t)sp[2]) !=
                sizeof(elf_long_text) - 1u) {
            return elf_stack_fail("long-content");
        }
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("long-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, exact_argv, 0) != 0) {
        return elf_stack_fail("max-args");
    }
    if (process.stack.argc != ELF64_MAX_ARGS) {
        return elf_stack_fail("max-args-count");
    }
    {
        const uint64_t *sp =
            (const uint64_t *)(uintptr_t)process.stack.initial_rsp;

        if (sp[ELF64_MAX_ARGS + 1u] != 0u ||
            sp[ELF64_MAX_ARGS + 2u] != 0u) {
            return elf_stack_fail("max-args-layout");
        }
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("max-args-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, 0, exact_envp) != 0) {
        return elf_stack_fail("max-envs");
    }
    if (process.stack.envc != ELF64_MAX_ENVS) {
        return elf_stack_fail("max-envs-count");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("max-envs-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, over_argv, 0) == 0) {
        return elf_stack_fail("over-args");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("over-args-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, 0, over_envp) == 0) {
        return elf_stack_fail("over-envs");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("over-envs-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, big_argv, 0) == 0) {
        return elf_stack_fail("stack-space");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("stack-space-unload");
    }

    elf_process_prepare(&process, VMM_PAGE_SIZE);
    if (elf64_build_stack(&process, small_argv, 0) == 0) {
        return elf_stack_fail("low-base");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("low-base-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP + 1u);
    if (elf64_build_stack(&process, small_argv, 0) == 0) {
        return elf_stack_fail("misaligned-base");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("misaligned-base-unload");
    }

    elf_process_prepare(&process, 0x0001008000000000ULL);
    if (elf64_build_stack(&process, small_argv, 0) == 0) {
        return elf_stack_fail("noncanonical-base");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("noncanonical-base-unload");
    }

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, long_argv, 0) != 0) {
        return elf_stack_fail("reclaim-warmup");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("reclaim-warmup-unload");
    }
    free_before = pmm_free_frames();

    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, long_argv, 0) != 0) {
        return elf_stack_fail("reclaim-build");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("reclaim-unload");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_stack_fail("reclaim");
    }

    /*
     * Building a second stack without an explicit unload must release the
     * previous mapping instead of leaking it.
     */
    free_before = pmm_free_frames();
    elf_process_prepare(&process, ELF_TEST_STACK_TOP);
    if (elf64_build_stack(&process, long_argv, 0) != 0) {
        return elf_stack_fail("rebuild-first");
    }
    {
        uint64_t first_base = process.stack.base;
        uint32_t first_pages = process.stack.pages;

        if (elf64_build_stack(&process, small_argv, 0) != 0) {
            (void)elf64_unload_process(&process);
            return elf_stack_fail("rebuild-second");
        }
        if (first_pages == 0u || first_base == 0u) {
            (void)elf64_unload_process(&process);
            return elf_stack_fail("rebuild-first-state");
        }
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_stack_fail("rebuild-unload");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_stack_fail("rebuild-reclaim");
    }

    serial_puts("RBOS_L4_ELF_STACK_EDGE_OK\n");
    return 0;
}

static int elf_low_base_test(void)
{
    struct elf64_image parsed;
    struct elf64_process process;
    const uint64_t bases[] = {
        ELF64_MIN_IMAGE_BASE,
        ELF64_MIN_IMAGE_BASE + VMM_PAGE_SIZE
    };
    const char *const argv[] = { "low", 0 };
    uint64_t headroom =
        (uint64_t)ELF64_MIN_STACK_HEADROOM_PAGES * VMM_PAGE_SIZE;
    uint64_t free_before = 0;
    uint64_t free_after;

    /*
     * The first pass installs the page-table hierarchy for the 4 GiB
     * boundary; those table frames are intentionally cached by the VMM.
     * Measure reclaim on the second pass once the tables are warm.
     */
    for (uint32_t pass = 0; pass < 2u; ++pass) {
        if (pass == 1u) {
            free_before = pmm_free_frames();
        }
        for (uint32_t index = 0; index < 2u; ++index) {
            uint32_t length = elf_build_baseline_at(elf_test_image,
                                                    bases[index],
                                                    bases[index]);

            if (elf64_parse(elf_test_image, length, &parsed) != 0) {
                return elf_fail("low-base-parse");
            }
            if (parsed.base != bases[index]) {
                return elf_fail("low-base-parsed-base");
            }
            elf_process_prepare(&process, 0);
            if (elf64_load_process(elf_test_image, length, &parsed,
                                   &process) != 0) {
                return elf_fail("low-base-load");
            }
            if (process.pages != 1u ||
                *(volatile const uint8_t *)(uintptr_t)bases[index] != 0x90u) {
                (void)elf64_unload_process(&process);
                return elf_fail("low-base-content");
            }
            if (elf64_build_stack(&process, argv, 0) != 0) {
                (void)elf64_unload_process(&process);
                return elf_fail("low-base-stack");
            }
            if (process.stack.base < parsed.end ||
                process.stack.initial_rsp < process.stack.base + headroom) {
                (void)elf64_unload_process(&process);
                return elf_fail("low-base-headroom");
            }
            if (elf64_unload_process(&process) != 0) {
                return elf_fail("low-base-unload");
            }
        }
    }

    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("low-base-reclaim");
    }
    serial_puts("RBOS_L4_ELF_LOW_BASE_OK\n");
    return 0;
}

static int elf_bss_bounds_test(void)
{
    struct elf64_image parsed;
    struct elf64_process process;
    uint64_t phys = 0;
    uint64_t flags = 0;
    uint64_t free_before = pmm_free_frames();
    uint64_t free_after;
    uint32_t length;

    /*
     * The program-header table ends exactly at EOF and the only PT_LOAD is
     * a filesz=0 BSS-only executable segment whose offset also equals EOF.
     * Both file-boundary checks must accept this layout.
     */
    memset(elf_test_image, 0, ELF_TEST_IMAGE_CAPACITY);
    elf_write_ident(elf_test_image);
    elf_store_u16(elf_test_image, OFF_E_TYPE, 2u);
    elf_store_u16(elf_test_image, OFF_E_MACHINE, 62u);
    elf_store_u32(elf_test_image, OFF_E_VERSION, 1u);
    elf_store_u64(elf_test_image, OFF_E_ENTRY, ELF_TEST_BASE);
    elf_store_u64(elf_test_image, OFF_E_PHOFF, PHDR_OFFSET);
    elf_store_u16(elf_test_image, OFF_E_EHSIZE, 64u);
    elf_store_u16(elf_test_image, OFF_E_PHENTSIZE, PHDR_SIZE);
    elf_store_u16(elf_test_image, OFF_E_PHNUM, 1u);
    elf_store_u32(elf_test_image, OFF_P0_TYPE, 1u);
    elf_store_u32(elf_test_image, OFF_P0_FLAGS, ELF_PF_R | ELF_PF_X);
    elf_store_u64(elf_test_image, OFF_P0_OFFSET, PHDR_OFFSET + PHDR_SIZE);
    elf_store_u64(elf_test_image, OFF_P0_VADDR, ELF_TEST_BASE);
    elf_store_u64(elf_test_image, OFF_P0_PADDR, ELF_TEST_BASE);
    elf_store_u64(elf_test_image, OFF_P0_FILESZ, 0u);
    elf_store_u64(elf_test_image, OFF_P0_MEMSZ, VMM_PAGE_SIZE);
    elf_store_u64(elf_test_image, OFF_P0_ALIGN, 1u);
    length = PHDR_OFFSET + PHDR_SIZE;

    if (elf64_parse(elf_test_image, length, &parsed) != 0 ||
        parsed.size != VMM_PAGE_SIZE) {
        return elf_fail("bss-bounds-parse");
    }
    elf_process_prepare(&process, 0);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) != 0) {
        return elf_fail("bss-bounds-load");
    }
    if (vmm_query_page(ELF_TEST_BASE, &phys, &flags) != 1 ||
        (flags & VMM_FLAG_WRITABLE) != 0 ||
        *(volatile const uint8_t *)(uintptr_t)ELF_TEST_BASE != 0u) {
        (void)elf64_unload_process(&process);
        return elf_fail("bss-bounds-page");
    }
    if (vmm_nx_supported() != 0 && (flags & VMM_FLAG_NX) != 0) {
        (void)elf64_unload_process(&process);
        return elf_fail("bss-bounds-exec");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_fail("bss-bounds-unload");
    }

    /*
     * A non-empty file payload ending exactly at EOF must also be accepted.
     */
    length = elf_build_baseline_at(elf_test_image, ELF_TEST_BASE,
                                   ELF_TEST_BASE);
    length = ELF_TEST_TEXT_OFFSET + ELF_TEST_TEXT_SIZE;
    if (elf64_parse(elf_test_image, length, &parsed) != 0) {
        return elf_fail("file-end-parse");
    }
    elf_process_prepare(&process, 0);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) != 0) {
        return elf_fail("file-end-load");
    }
    if (*(volatile const uint8_t *)(uintptr_t)ELF_TEST_BASE != 0x90u) {
        (void)elf64_unload_process(&process);
        return elf_fail("file-end-content");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_fail("file-end-unload");
    }

    /*
     * A separate RW BSS-only PT_LOAD after an RX text page must stay
     * writable, execute-free and zero-filled.
     */
    memset(elf_test_image, 0, ELF_TEST_IMAGE_CAPACITY);
    elf_write_ident(elf_test_image);
    elf_store_u16(elf_test_image, OFF_E_TYPE, 2u);
    elf_store_u16(elf_test_image, OFF_E_MACHINE, 62u);
    elf_store_u32(elf_test_image, OFF_E_VERSION, 1u);
    elf_store_u64(elf_test_image, OFF_E_ENTRY, ELF_TEST_BASE);
    elf_store_u64(elf_test_image, OFF_E_PHOFF, PHDR_OFFSET);
    elf_store_u16(elf_test_image, OFF_E_EHSIZE, 64u);
    elf_store_u16(elf_test_image, OFF_E_PHENTSIZE, PHDR_SIZE);
    elf_store_u16(elf_test_image, OFF_E_PHNUM, 2u);
    elf_store_u32(elf_test_image, OFF_P0_TYPE, 1u);
    elf_store_u32(elf_test_image, OFF_P0_FLAGS, ELF_PF_R | ELF_PF_X);
    elf_store_u64(elf_test_image, OFF_P0_OFFSET, ELF_TEST_TEXT_OFFSET);
    elf_store_u64(elf_test_image, OFF_P0_VADDR, ELF_TEST_BASE);
    elf_store_u64(elf_test_image, OFF_P0_PADDR, ELF_TEST_BASE);
    elf_store_u64(elf_test_image, OFF_P0_FILESZ, 0x10u);
    elf_store_u64(elf_test_image, OFF_P0_MEMSZ, 0x10u);
    elf_store_u64(elf_test_image, OFF_P0_ALIGN, VMM_PAGE_SIZE);
    elf_store_u32(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 0u, 1u);
    elf_store_u32(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 4u,
                  ELF_PF_R | ELF_PF_W);
    elf_store_u64(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 8u, 0x2000u);
    elf_store_u64(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 16u,
                  ELF_TEST_BASE + 0x2000u);
    elf_store_u64(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 24u,
                  ELF_TEST_BASE + 0x2000u);
    elf_store_u64(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 32u, 0u);
    elf_store_u64(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 40u, 0x100u);
    elf_store_u64(elf_test_image, PHDR_OFFSET + PHDR_SIZE + 48u,
                  VMM_PAGE_SIZE);
    for (uint32_t index = 0; index < 0x10u; ++index) {
        elf_test_image[ELF_TEST_TEXT_OFFSET + index] = 0x90u;
    }
    length = 0x2010u;

    if (elf64_parse(elf_test_image, length, &parsed) != 0) {
        return elf_fail("bss-rw-parse");
    }
    elf_process_prepare(&process, 0);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) != 0) {
        return elf_fail("bss-rw-load");
    }
    if (vmm_query_page(ELF_TEST_BASE + 0x2000u, &phys, &flags) != 1 ||
        (flags & VMM_FLAG_WRITABLE) == 0 ||
        *(volatile const uint8_t *)(uintptr_t)(ELF_TEST_BASE + 0x2000u) !=
            0u) {
        (void)elf64_unload_process(&process);
        return elf_fail("bss-rw-page");
    }
    *(volatile uint8_t *)(uintptr_t)(ELF_TEST_BASE + 0x2000u) = 0x5Au;
    if (*(volatile const uint8_t *)(uintptr_t)(ELF_TEST_BASE + 0x2000u) !=
        0x5Au) {
        (void)elf64_unload_process(&process);
        return elf_fail("bss-rw-write");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_fail("bss-rw-unload");
    }

    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("bss-bounds-reclaim");
    }
    serial_puts("RBOS_L4_ELF_BSS_BOUNDS_OK\n");
    return 0;
}

static int elf_null_api_test(void)
{
    struct elf64_image parsed;
    struct elf64_process process;
    uint8_t tiny[1] = { 0u };
    const char *const argv[] = { "x", 0 };

    memset(&parsed, 0, sizeof(parsed));
    memset(&process, 0, sizeof(process));

    if (elf64_parse(0, 0u, &parsed) == 0 ||
        elf64_parse(tiny, 0u, 0) == 0 ||
        elf64_load_process(0, 0u, 0, 0) == 0 ||
        elf64_build_stack(0, argv, 0) == 0 ||
        elf64_execve(0, 0, argv, 0, &process) == 0 ||
        elf64_execve_with_buffer(0, 0, argv, 0, &process, tiny,
                                 sizeof(tiny)) == 0 ||
        elf64_execve_with_buffer(ul_vfs(), ELF_PAYLOAD_PATH, argv, 0,
                                 &process, 0, 0u) == 0 ||
        elf64_unload_process(0) == 0) {
        return elf_fail("null-api");
    }

    serial_puts("RBOS_L4_ELF_NULL_API_OK\n");
    return 0;
}

static int elf_unload_forge_test(void)
{
    struct elf64_process process;
    uint64_t free_before;
    uint64_t free_after;

    free_before = pmm_free_frames();

    elf_process_prepare(&process, 0);
    process.base = 0xFFFF800000000000ULL;
    process.pages = 1u;
    if (elf64_unload_process(&process) == 0 ||
        elf_process_is_zero(&process) == 0) {
        return elf_fail("forged-kernel-base");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("forged-kernel-reclaim");
    }

    elf_process_prepare(&process, 0);
    process.base = VMM_PAGE_SIZE;
    process.pages = 1u;
    if (elf64_unload_process(&process) == 0 ||
        elf_process_is_zero(&process) == 0) {
        return elf_fail("forged-identity-base");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("forged-identity-reclaim");
    }

    elf_process_prepare(&process, 0);
    process.stack.base = 0xFFFF800000000000ULL;
    process.stack.pages = 1u;
    if (elf64_unload_process(&process) == 0 ||
        elf_process_is_zero(&process) == 0) {
        return elf_fail("forged-stack-base");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("forged-stack-reclaim");
    }

    elf_process_prepare(&process, 0);
    process.base = ELF_TEST_BASE + 1u;
    process.pages = 1u;
    if (elf64_unload_process(&process) == 0 ||
        elf_process_is_zero(&process) == 0) {
        return elf_fail("forged-misaligned-base");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("forged-misaligned-reclaim");
    }

    serial_puts("RBOS_L4_ELF_UNLOAD_FORGE_OK\n");
    return 0;
}

static int elf_stack_exec_edge_test(void)
{
    struct elf64_process process;
    const char *argv[] = { elf_edge_arg_a, elf_edge_arg_b, 0 };
    const char *envp[ELF64_MAX_ENVS + 1u];
    uint64_t headroom =
        (uint64_t)ELF64_MIN_STACK_HEADROOM_PAGES * VMM_PAGE_SIZE;
    uint64_t free_before;
    uint64_t free_after;
    int result;

    memset(elf_edge_arg_a, 'A', sizeof(elf_edge_arg_a) - 1u);
    elf_edge_arg_a[sizeof(elf_edge_arg_a) - 1u] = '\0';
    memset(elf_edge_arg_b, 'B', sizeof(elf_edge_arg_b) - 1u);
    elf_edge_arg_b[sizeof(elf_edge_arg_b) - 1u] = '\0';

    for (uint32_t index = 0; index < 3u; ++index) {
        envp[index] = elf_envp[index];
    }
    for (uint32_t index = 3u; index < ELF64_MAX_ENVS; ++index) {
        envp[index] = elf_edge_arg_a;
    }
    envp[ELF64_MAX_ENVS] = 0;

    free_before = pmm_free_frames();

    if (elf64_execve_with_buffer(ul_vfs(), ELF_PAYLOAD_PATH, elf_no_vector,
                                 elf_no_vector, &process, elf_edge_exec_buffer,
                                 sizeof(elf_edge_exec_buffer)) != 0) {
        return elf_fail("stack-exec-load");
    }
    if (elf64_build_stack(&process, argv, 0) != 0) {
        (void)elf64_unload_process(&process);
        return elf_fail("stack-exec-build-argv");
    }
    if (process.stack.initial_rsp < process.stack.base + headroom) {
        (void)elf64_unload_process(&process);
        return elf_fail("stack-exec-argv-headroom");
    }
    result = elf64_enter(process.entry, process.stack.initial_rsp);
    if ((uint32_t)result != (uint32_t)-10) {
        (void)elf64_unload_process(&process);
        return elf_fail("stack-exec-argv-enter");
    }

    if (elf64_build_stack(&process, elf_argv, envp) != 0) {
        (void)elf64_unload_process(&process);
        return elf_fail("stack-exec-build-envp");
    }
    if (process.stack.initial_rsp < process.stack.base + headroom) {
        (void)elf64_unload_process(&process);
        return elf_fail("stack-exec-envp-headroom");
    }
    result = elf64_enter(process.entry, process.stack.initial_rsp);
    if ((uint32_t)result != (uint32_t)-13) {
        (void)elf64_unload_process(&process);
        return elf_fail("stack-exec-envp-enter");
    }

    if (elf64_unload_process(&process) != 0) {
        return elf_fail("stack-exec-unload");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_fail("stack-exec-reclaim");
    }

    serial_puts("RBOS_L4_ELF_STACK_EXEC_EDGE_OK\n");
    return 0;
}

static int elf_permission_test(void)
{
    struct elf64_image parsed;
    struct elf64_process process;
    uint64_t phys = 0;
    uint64_t text_flags = 0;
    uint64_t data_flags = 0;
    uint64_t free_before;
    uint64_t free_after;
    uint32_t length = elf_build_rx_rw(elf_test_image);

    if (elf64_parse(elf_test_image, length, &parsed) != 0) {
        return elf_perm_fail("parse");
    }

    elf_process_prepare(&process, 0);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) != 0) {
        return elf_perm_fail("load");
    }

    if (vmm_query_page(ELF_TEST_BASE, &phys, &text_flags) == 0 ||
        vmm_query_page(ELF_TEST_BASE + VMM_PAGE_SIZE, &phys, &data_flags) ==
            0) {
        (void)elf64_unload_process(&process);
        return elf_perm_fail("query");
    }
    if ((text_flags & VMM_FLAG_WRITABLE) != 0) {
        (void)elf64_unload_process(&process);
        return elf_perm_fail("text-writable");
    }
    if ((data_flags & VMM_FLAG_WRITABLE) == 0) {
        (void)elf64_unload_process(&process);
        return elf_perm_fail("data-readonly");
    }
    if (vmm_nx_supported() != 0) {
        if ((text_flags & VMM_FLAG_NX) != 0) {
            (void)elf64_unload_process(&process);
            return elf_perm_fail("text-nx");
        }
        if ((data_flags & VMM_FLAG_NX) == 0) {
            (void)elf64_unload_process(&process);
            return elf_perm_fail("data-exec");
        }
    }
    if (*(volatile const uint8_t *)(uintptr_t)ELF_TEST_BASE != 0x90u) {
        (void)elf64_unload_process(&process);
        return elf_perm_fail("text-copy");
    }
    if (*(volatile const uint8_t *)(uintptr_t)(ELF_TEST_BASE +
                                               VMM_PAGE_SIZE) != 0x42u) {
        (void)elf64_unload_process(&process);
        return elf_perm_fail("data-copy");
    }

    if (elf64_unload_process(&process) != 0) {
        return elf_perm_fail("unload");
    }
    free_before = pmm_free_frames();

    elf_process_prepare(&process, 0);
    if (elf64_load_process(elf_test_image, length, &parsed, &process) != 0) {
        return elf_perm_fail("reclaim-load");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_perm_fail("reclaim-unload");
    }
    free_after = pmm_free_frames();
    if (free_after != free_before) {
        return elf_perm_fail("reclaim");
    }

    serial_puts("RBOS_L4_ELF_PERM_OK TEXT_WRITABLE=0 DATA_WRITABLE=1 NX=");
    serial_write_hex((uint64_t)(vmm_nx_supported() != 0 ? 1u : 0u));
    serial_puts("\n");
    return 0;
}

static int elf_execve_error_test(void)
{
    struct elf64_process process;
    uint8_t tiny_buffer[32];

    elf_process_poison(&process);
    if (elf64_execve(ul_vfs(), ELF_TEST_MISSING_PATH, elf_no_vector,
                     elf_no_vector, &process) == 0) {
        return elf_execve_fail("missing");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_execve_fail("missing-stale");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_execve_fail("missing-unload");
    }

    if (vfs_create(ul_vfs(), ELF_TEST_EMPTY_PATH, 0644u) != 0) {
        return elf_execve_fail("create-empty");
    }
    elf_process_poison(&process);
    if (elf64_execve(ul_vfs(), ELF_TEST_EMPTY_PATH, elf_no_vector,
                     elf_no_vector, &process) == 0) {
        return elf_execve_fail("empty");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_execve_fail("empty-stale");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_execve_fail("empty-unload");
    }

    elf_process_poison(&process);
    if (elf64_execve(ul_vfs(), "/tmp", elf_no_vector, elf_no_vector,
                     &process) == 0) {
        return elf_execve_fail("directory");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_execve_fail("directory-stale");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_execve_fail("directory-unload");
    }

    elf_process_poison(&process);
    if (elf64_execve_with_buffer(ul_vfs(), ELF_PAYLOAD_PATH, elf_argv,
                                 elf_envp, &process, tiny_buffer,
                                 sizeof(tiny_buffer)) == 0) {
        return elf_execve_fail("oversized");
    }
    if (elf_process_is_zero(&process) == 0) {
        return elf_execve_fail("oversized-stale");
    }
    if (elf64_unload_process(&process) != 0) {
        return elf_execve_fail("oversized-unload");
    }

    serial_puts("RBOS_L4_ELF_EXECVE_ERROR_OK\n");
    return 0;
}

static int elf_selftest_impl(void)
{
    struct elf64_image parsed;
    struct elf64_process process;
    uint64_t phys = 0;
    uint64_t page_flags = 0;
    uint32_t length = 0;
    int result;

    if (vfs_read_file(ul_vfs(), ELF_PAYLOAD_PATH, elf_payload_image,
                      sizeof(elf_payload_image), &length) != 0) {
        return elf_fail("read");
    }
    if (length == 0) {
        return elf_fail("empty");
    }

    if (elf64_parse(elf_payload_image, length, &parsed) != 0) {
        return elf_fail("parse");
    }

    serial_puts("RBOS_L4_ELF_PARSE_OK ENTRY=");
    serial_write_hex(parsed.entry);
    serial_puts(" SEGMENTS=");
    serial_write_hex((uint64_t)parsed.segments);
    serial_puts(" BASE=");
    serial_write_hex(parsed.base);
    serial_puts(" SIZE=");
    serial_write_hex(parsed.size);
    serial_puts("\n");

    if (elf_run_reject_cases() != 0) {
        return elf_fail("reject");
    }
    if (elf_load_reject_test() != 0) {
        return -1;
    }
    if (elf_execve_error_test() != 0) {
        return -1;
    }
    if (elf_stack_edge_test() != 0) {
        return -1;
    }
    if (elf_permission_test() != 0) {
        return -1;
    }
    if (elf_low_base_test() != 0) {
        return -1;
    }
    if (elf_bss_bounds_test() != 0) {
        return -1;
    }
    if (elf_null_api_test() != 0) {
        return -1;
    }
    if (elf_unload_forge_test() != 0) {
        return -1;
    }
    if (elf_stack_exec_edge_test() != 0) {
        return -1;
    }

    if (elf64_execve(ul_vfs(), ELF_PAYLOAD_PATH, elf_argv, elf_envp,
                     &process) != 0) {
        return elf_fail("execve");
    }

    for (uint32_t page = 0; page < process.pages; ++page) {
        uint64_t virt = process.base + (uint64_t)page * VMM_PAGE_SIZE;

        if (vmm_query_page(virt, &phys, &page_flags) != 1) {
            (void)elf64_unload_process(&process);
            return elf_fail("payload-page-query");
        }
        if ((page_flags & VMM_FLAG_WRITABLE) != 0 &&
            vmm_nx_supported() != 0 &&
            (page_flags & VMM_FLAG_NX) == 0) {
            (void)elf64_unload_process(&process);
            return elf_fail("payload-wx");
        }
        if (virt == (process.entry & ~(VMM_PAGE_SIZE - 1u))) {
            if ((page_flags & VMM_FLAG_WRITABLE) != 0) {
                (void)elf64_unload_process(&process);
                return elf_fail("payload-entry-writable");
            }
            if (vmm_nx_supported() != 0 &&
                (page_flags & VMM_FLAG_NX) != 0) {
                (void)elf64_unload_process(&process);
                return elf_fail("payload-entry-nx");
            }
        }
    }

    serial_puts("RBOS_L6_ELF_EXECVE_OK PATH=");
    serial_puts(ELF_PAYLOAD_PATH);
    serial_puts(" ENTRY=");
    serial_write_hex(process.entry);
    serial_puts("\n");

    serial_puts("RBOS_L4_ELF_LOAD_OK PAGES=");
    serial_write_hex((uint64_t)process.pages);
    serial_puts("\n");

    serial_puts("RBOS_L4_ELF_STACK_OK ARGC=");
    serial_write_hex((uint64_t)process.stack.argc);
    serial_puts(" ENVC=");
    serial_write_hex((uint64_t)process.stack.envc);
    serial_puts("\n");

    serial_puts("RBOS_L6_ELF_STACK_OK RSP=");
    serial_write_hex(process.stack.initial_rsp);
    serial_puts(" BASE=");
    serial_write_hex(process.stack.base);
    serial_puts(" PAGES=");
    serial_write_hex((uint64_t)process.stack.pages);
    serial_puts("\n");

    result = elf64_enter(process.entry, process.stack.initial_rsp);

    serial_puts("RBOS_L4_ELF_EXEC_OK RET=");
    serial_write_hex((uint64_t)(uint32_t)result);
    serial_puts("\n");

    if ((uint32_t)result != ELF_PAYLOAD_MAGIC) {
        (void)elf64_unload_process(&process);
        return elf_fail("return");
    }

    if (elf64_unload_process(&process) != 0 ||
        elf64_unload_process(&process) != 0) {
        return elf_fail("unload");
    }

    /*
     * Re-run the execve path with a caller-provided buffer now that the
     * image and stack page tables have been warmed, and prove both the
     * load and the stack pages are reclaimed after a successful exec.
     */
    {
        uint64_t free_before = pmm_free_frames();
        uint64_t free_after;

        if (elf64_execve_with_buffer(ul_vfs(), ELF_PAYLOAD_PATH, elf_argv,
                                     elf_envp, &process, elf_exec_buffer,
                                     sizeof(elf_exec_buffer)) != 0) {
            return elf_fail("reclaim-exec");
        }
        if (elf64_unload_process(&process) != 0) {
            return elf_fail("reclaim-exec-unload");
        }
        free_after = pmm_free_frames();
        if (free_after != free_before) {
            return elf_fail("reclaim-exec-pages");
        }
    }

    serial_puts("RBOS_L6_ELF_EXEC_OK\n");
    serial_puts("RBOS_L4_ELF_OK\n");
    serial_flush();
    return 0;
}

int elf_selftest(void)
{
    uint64_t flags = uaccess_user_enter();
    int result = elf_selftest_impl();

    uaccess_user_leave(flags);
    return result;
}
