#include "acpi.h"
#include "io.h"
#include "serial.h"
#include "vmm.h"

#define ACPI_RSDP_SIGNATURE "RSD PTR "
#define ACPI_RSDT_SIGNATURE "RSDT"
#define ACPI_XSDT_SIGNATURE "XSDT"
#define ACPI_FADT_SIGNATURE "FACP"
#define ACPI_DSDT_SIGNATURE "DSDT"
#define ACPI_SSDT_SIGNATURE "SSDT"

#define ACPI_RSDP_V1_LENGTH 20u
#define ACPI_RSDP_V2_LENGTH 36u
#define ACPI_TABLE_HEADER_LENGTH 36u

#define ACPI_FADT_DSDT 0x28u
#define ACPI_FADT_SMI_CMD 0x30u
#define ACPI_FADT_ACPI_ENABLE 0x34u
#define ACPI_FADT_PM1A_CNT 0x40u
#define ACPI_FADT_PM1B_CNT 0x44u
#define ACPI_FADT_X_DSDT 0x8Cu
#define ACPI_FADT_X_PM1A_CNT 0xACu
#define ACPI_FADT_X_PM1B_CNT 0xB8u
#define ACPI_GAS_LENGTH 12u
#define ACPI_GAS_SPACE_SYSTEM_IO 1u

#define ACPI_PM1_CNT_SCI_EN 0x0001u
#define ACPI_PM1_CNT_SLP_EN 0x2000u
#define ACPI_SLP_TYP_SHIFT 10u
#define ACPI_DEFAULT_S5_TYPE 5u

#define ACPI_S5_PACKAGE_OP 0x12u

#define ACPI_AML_NAME_OP 0x08u
#define ACPI_AML_ROOT_CHAR 0x5Cu
#define ACPI_AML_PARENT_PREFIX 0x5Eu
#define ACPI_AML_DUAL_NAME_PREFIX 0x2Eu
#define ACPI_AML_MULTI_NAME_PREFIX 0x2Fu
#define ACPI_AML_NAMESEG_LENGTH 4u
#define ACPI_AML_TEST_CAPACITY 64u

struct acpi_state {
    uint64_t rsdp_address;
    uint64_t root_address;
    uint64_t fadt_address;
    uint64_t dsdt_address;
    uint16_t pm1a_cnt;
    uint16_t pm1b_cnt;
    uint8_t smi_cmd;
    uint8_t acpi_enable;
    uint8_t revision;
    uint8_t slp_typa;
    uint8_t slp_typb;
    uint32_t fadt_length;
    int s5_found;
    int ready;
};

static struct acpi_state acpi;

static __attribute__((noinline)) uint8_t read_u8(uint64_t address)
{
    return *(const volatile uint8_t *)(uintptr_t)address;
}

static __attribute__((noinline)) uint16_t read_u16(uint64_t address)
{
    return *(const volatile uint16_t *)(uintptr_t)address;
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

static int signature_equals(uint64_t address, const char *signature)
{
    for (uint32_t index = 0; index < 4; ++index) {
        if (read_u8(address + index) != (uint8_t)signature[index]) {
            return 0;
        }
    }

    return 1;
}

static int checksum_ok(uint64_t address, uint32_t length)
{
    uint8_t sum = 0;

    if (length == 0 || length > ACPI_TABLE_MAX_LENGTH) {
        return 0;
    }
    if (vmm_identity_range(address, length) == 0) {
        return 0;
    }

    for (uint32_t index = 0; index < length; ++index) {
        sum = (uint8_t)(sum + read_u8(address + index));
    }

    return sum == 0;
}

static uint32_t table_length(uint64_t address, const char *signature)
{
    uint32_t length;

    if (address == 0 ||
        vmm_identity_range(address, ACPI_TABLE_HEADER_LENGTH) == 0) {
        return 0;
    }
    if (signature_equals(address, signature) == 0) {
        return 0;
    }

    length = read_u32(address + 4u);
    if (length < ACPI_TABLE_HEADER_LENGTH || length > ACPI_TABLE_MAX_LENGTH) {
        return 0;
    }
    if (vmm_identity_range(address, length) == 0) {
        return 0;
    }

    return length;
}

static int rsdp_valid(uint64_t address)
{
    uint8_t revision;
    uint32_t length;

    if (signature_equals(address, ACPI_RSDP_SIGNATURE) == 0) {
        return 0;
    }
    if (checksum_ok(address, ACPI_RSDP_V1_LENGTH) == 0) {
        return 0;
    }

    revision = read_u8(address + 15u);
    if (revision >= 2u) {
        length = read_u32(address + 20u);
        if (length < ACPI_RSDP_V2_LENGTH || length > 4096u) {
            return 0;
        }
        if (checksum_ok(address, length) == 0) {
            return 0;
        }
    }

    return 1;
}

static uint64_t scan_for_rsdp(uint64_t start, uint64_t end)
{
    for (uint64_t address = start; address + ACPI_RSDP_V1_LENGTH <= end;
         address += 16u) {
        if (rsdp_valid(address) != 0) {
            return address;
        }
    }

    return 0;
}

static uint64_t find_rsdp(void)
{
    uint64_t ebda;
    uint64_t address;

    ebda = (uint64_t)read_u16(0x40Eu) << 4;
    if (ebda >= 0x400u && ebda < 0xA0000u) {
        address = scan_for_rsdp(ebda, ebda + 1024u);
        if (address != 0) {
            return address;
        }
    }

    return scan_for_rsdp(0xE0000u, 0x100000u);
}

static int find_root_table(uint64_t rsdp, uint64_t *root)
{
    uint8_t revision = read_u8(rsdp + 15u);
    uint64_t rsdt = read_u32(rsdp + 16u);
    uint32_t length;

    if (revision >= 2u) {
        uint64_t xsdt = read_u64(rsdp + 24u);

        length = table_length(xsdt, ACPI_XSDT_SIGNATURE);
        if (length != 0 && checksum_ok(xsdt, length) != 0) {
            *root = xsdt;
            return 0;
        }
    }

    length = table_length(rsdt, ACPI_RSDT_SIGNATURE);
    if (length == 0 || checksum_ok(rsdt, length) == 0) {
        return -1;
    }

    *root = rsdt;
    return 0;
}

static uint64_t find_table_in_root(uint64_t root, const char *signature)
{
    uint32_t length;
    uint32_t entries;
    uint32_t entry_size;

    length = table_length(root, ACPI_XSDT_SIGNATURE);
    if (length != 0) {
        entry_size = 8u;
    } else {
        length = table_length(root, ACPI_RSDT_SIGNATURE);
        if (length == 0) {
            return 0;
        }
        entry_size = 4u;
    }

    if (checksum_ok(root, length) == 0) {
        return 0;
    }

    entries = (length - ACPI_TABLE_HEADER_LENGTH) / entry_size;

    for (uint32_t index = 0; index < entries; ++index) {
        uint64_t entry_address = root + ACPI_TABLE_HEADER_LENGTH +
                                 (uint64_t)index * entry_size;
        uint64_t table = entry_size == 8u ? read_u64(entry_address)
                                          : read_u32(entry_address);

        if (table == 0) {
            continue;
        }
        if (vmm_identity_range(table, ACPI_TABLE_HEADER_LENGTH) == 0) {
            continue;
        }
        if (signature_equals(table, signature) != 0) {
            return table;
        }
    }

    return 0;
}

static uint64_t find_table(uint64_t rsdp, uint64_t root,
                           const char *signature)
{
    uint64_t table = find_table_in_root(root, signature);

    if (table != 0) {
        return table;
    }

    if (rsdp != 0) {
        uint64_t rsdt = read_u32(rsdp + 16u);

        if (rsdt != 0 && rsdt != root) {
            return find_table_in_root(rsdt, signature);
        }
    }

    return 0;
}

uint64_t acpi_find_table(const char *signature)
{
    uint64_t rsdp;
    uint64_t root;

    if (signature == 0) {
        return 0;
    }

    rsdp = acpi.rsdp_address != 0 ? acpi.rsdp_address : find_rsdp();
    if (rsdp == 0) {
        return 0;
    }

    if (acpi.root_address == 0) {
        if (find_root_table(rsdp, &root) != 0) {
            return 0;
        }
        acpi.root_address = root;
    }
    acpi.rsdp_address = rsdp;

    return find_table(rsdp, acpi.root_address, signature);
}

static int aml_pkg_length(uint64_t address, uint64_t end,
                          uint32_t *length, uint32_t *consumed)
{
    uint8_t lead;
    uint32_t count;
    uint32_t value;
    uint32_t offset = 1;

    if (address >= end) {
        return -1;
    }

    lead = read_u8(address);
    count = (uint32_t)(lead >> 6);
    value = lead & (count == 0 ? 0x3Fu : 0x0Fu);

    for (uint32_t index = 0; index < count; ++index) {
        if (address + offset >= end) {
            return -1;
        }
        value |= (uint32_t)read_u8(address + offset) << (4u + index * 8u);
        offset++;
    }

    *length = value;
    *consumed = offset;
    return 0;
}

static int aml_integer(uint64_t address, uint64_t end,
                       uint32_t *value, uint32_t *consumed)
{
    uint8_t opcode;
    uint32_t size;

    if (address >= end) {
        return -1;
    }

    opcode = read_u8(address);

    switch (opcode) {
    case 0x00u:
        *value = 0;
        *consumed = 1;
        return 0;
    case 0x01u:
        *value = 1;
        *consumed = 1;
        return 0;
    case 0x0Au:
        size = 1;
        *consumed = 2;
        break;
    case 0x0Bu:
        size = 2;
        *consumed = 3;
        break;
    case 0x0Cu:
        size = 4;
        *consumed = 5;
        break;
    case 0x0Eu:
        size = 8;
        *consumed = 9;
        break;
    default:
        return -1;
    }

    if (*consumed > end - address) {
        return -1;
    }

    if (size == 1u) {
        *value = read_u8(address + 1u);
    } else if (size == 2u) {
        *value = read_u16(address + 1u);
    } else if (size == 4u) {
        *value = read_u32(address + 1u);
    } else {
        *value = (uint32_t)read_u64(address + 1u);
    }

    return 0;
}

static int aml_nameseg_is_s5(uint64_t address, uint64_t end)
{
    if (address + ACPI_AML_NAMESEG_LENGTH > end) {
        return 0;
    }

    return read_u8(address) == 0x5Fu &&
           read_u8(address + 1u) == 0x53u &&
           read_u8(address + 2u) == 0x35u &&
           read_u8(address + 3u) == 0x5Fu;
}

/*
 * Match a NameOp whose NameString resolves to _S5_.  Firmware may emit the
 * name unprefixed, root-prefixed (\_S5_), parent-prefixed, or as the final
 * segment of a dual/multi-name path, so all encodings are accepted.
 */
static int aml_s5_name_end(uint64_t address, uint64_t end, uint64_t *name_end)
{
    uint64_t cursor;

    if (address >= end || read_u8(address) != ACPI_AML_NAME_OP) {
        return 0;
    }

    cursor = address + 1u;
    if (cursor < end && read_u8(cursor) == ACPI_AML_ROOT_CHAR) {
        cursor++;
    }
    while (cursor < end && read_u8(cursor) == ACPI_AML_PARENT_PREFIX) {
        cursor++;
    }
    if (cursor >= end) {
        return 0;
    }

    if (read_u8(cursor) == ACPI_AML_DUAL_NAME_PREFIX) {
        cursor++;
        if (!aml_nameseg_is_s5(cursor + ACPI_AML_NAMESEG_LENGTH, end)) {
            return 0;
        }
        *name_end = cursor + 2u * ACPI_AML_NAMESEG_LENGTH;
        return 1;
    }

    if (read_u8(cursor) == ACPI_AML_MULTI_NAME_PREFIX) {
        uint8_t count;
        uint64_t last;

        cursor++;
        if (cursor >= end) {
            return 0;
        }
        count = read_u8(cursor++);
        if (count == 0) {
            return 0;
        }
        last = cursor + (uint64_t)(count - 1u) * ACPI_AML_NAMESEG_LENGTH;
        if (!aml_nameseg_is_s5(last, end)) {
            return 0;
        }
        *name_end = cursor + (uint64_t)count * ACPI_AML_NAMESEG_LENGTH;
        return 1;
    }

    if (!aml_nameseg_is_s5(cursor, end)) {
        return 0;
    }

    *name_end = cursor + ACPI_AML_NAMESEG_LENGTH;
    return 1;
}

static int find_s5_in_table(uint64_t table, uint32_t length,
                            uint8_t *slp_typa, uint8_t *slp_typb)
{
    uint64_t end;

    if (table == 0 || length < ACPI_TABLE_HEADER_LENGTH) {
        return -1;
    }
    if (vmm_identity_range(table, length) == 0) {
        return -1;
    }

    end = table + length;
    for (uint32_t index = ACPI_TABLE_HEADER_LENGTH; index + 5u <= length;
         ++index) {
        uint64_t cursor;
        uint64_t name_end;
        uint64_t package_start;
        uint64_t package_end;
        uint32_t consumed;
        uint32_t package_length;
        uint32_t elements;
        uint32_t declared;
        uint32_t value;
        uint32_t values[2];
        uint32_t found = 0;

        if (aml_s5_name_end(table + index, end, &name_end) == 0) {
            continue;
        }

        cursor = name_end;
        if (cursor >= end || read_u8(cursor) != ACPI_S5_PACKAGE_OP) {
            continue;
        }
        cursor++;
        package_start = cursor;
        if (aml_pkg_length(package_start, end, &package_length,
                           &consumed) != 0) {
            continue;
        }
        if (package_length < consumed + 1u) {
            continue;
        }
        if ((uint64_t)package_length > end - package_start) {
            continue;
        }
        package_end = package_start + package_length;

        cursor = package_start + consumed;
        if (cursor >= package_end) {
            continue;
        }
        elements = read_u8(cursor);
        declared = elements;
        cursor++;

        while (found < 2u && elements > 0) {
            if (aml_integer(cursor, package_end, &value, &consumed) != 0) {
                break;
            }
            values[found++] = value;
            cursor += consumed;
            elements--;
        }

        if (found == 0) {
            continue;
        }
        if (declared >= 2u && found < 2u) {
            continue;
        }

        *slp_typa = (uint8_t)(values[0] & 0x07u);
        *slp_typb = (uint8_t)((found >= 2u ? values[1] : values[0]) & 0x07u);
        return 0;
    }

    return -1;
}

static int find_s5_in_root(uint64_t root, uint8_t *slp_typa,
                           uint8_t *slp_typb)
{
    uint32_t length;
    uint32_t entries;
    uint32_t entry_size;

    length = table_length(root, ACPI_XSDT_SIGNATURE);
    if (length != 0) {
        entry_size = 8u;
    } else {
        length = table_length(root, ACPI_RSDT_SIGNATURE);
        if (length == 0) {
            return -1;
        }
        entry_size = 4u;
    }

    if (checksum_ok(root, length) == 0) {
        return -1;
    }

    entries = (length - ACPI_TABLE_HEADER_LENGTH) / entry_size;

    for (uint32_t index = 0; index < entries; ++index) {
        uint64_t entry_address = root + ACPI_TABLE_HEADER_LENGTH +
                                 (uint64_t)index * entry_size;
        uint64_t table = entry_size == 8u ? read_u64(entry_address)
                                          : read_u32(entry_address);
        uint32_t table_size;

        if (table == 0) {
            continue;
        }
        if (vmm_identity_range(table, ACPI_TABLE_HEADER_LENGTH) == 0) {
            continue;
        }
        table_size = table_length(table, ACPI_SSDT_SIGNATURE);
        if (table_size == 0 || checksum_ok(table, table_size) == 0) {
            continue;
        }
        if (find_s5_in_table(table, table_size, slp_typa, slp_typb) == 0) {
            return 0;
        }
    }

    return -1;
}

static int find_s5_types(uint64_t rsdp, uint64_t root, uint64_t dsdt,
                         uint8_t *slp_typa, uint8_t *slp_typb)
{
    uint32_t length;

    length = table_length(dsdt, ACPI_DSDT_SIGNATURE);
    if (length != 0 && checksum_ok(dsdt, length) != 0 &&
        find_s5_in_table(dsdt, length, slp_typa, slp_typb) == 0) {
        return 0;
    }

    if (find_s5_in_root(root, slp_typa, slp_typb) == 0) {
        return 0;
    }

    if (rsdp != 0) {
        uint64_t rsdt = read_u32(rsdp + 16u);

        if (rsdt != 0 && rsdt != root &&
            find_s5_in_root(rsdt, slp_typa, slp_typb) == 0) {
            return 0;
        }
    }

    return -1;
}

static uint64_t fadt_dsdt_address(uint64_t fadt, uint32_t fadt_length,
                                  uint8_t revision)
{
    uint64_t dsdt = read_u32(fadt + ACPI_FADT_DSDT);

    if (revision >= 2u && fadt_length >= ACPI_FADT_X_DSDT + 8u) {
        uint64_t extended = read_u64(fadt + ACPI_FADT_X_DSDT);

        if (extended != 0) {
            dsdt = extended;
        }
    }

    if (dsdt != 0 &&
        vmm_identity_range(dsdt, ACPI_TABLE_HEADER_LENGTH) == 0) {
        uint64_t legacy = read_u32(fadt + ACPI_FADT_DSDT);

        if (legacy != 0 &&
            vmm_identity_range(legacy, ACPI_TABLE_HEADER_LENGTH) != 0) {
            dsdt = legacy;
        } else {
            dsdt = 0;
        }
    }

    return dsdt;
}

static uint16_t fadt_pm1_port(uint64_t fadt, uint32_t fadt_length,
                              uint32_t offset)
{
    uint64_t address;

    if (offset + ACPI_GAS_LENGTH > fadt_length) {
        return 0;
    }
    if (read_u8(fadt + offset) != ACPI_GAS_SPACE_SYSTEM_IO) {
        return 0;
    }

    address = read_u64(fadt + offset + 4u);
    if (address == 0 || address > 0xFFFFu) {
        return 0;
    }

    return (uint16_t)address;
}

int acpi_init(void)
{
    uint64_t rsdp;
    uint64_t root;
    uint64_t fadt;
    uint64_t dsdt;
    uint32_t fadt_length;

    acpi.ready = 0;
    acpi.root_address = 0;

    rsdp = find_rsdp();
    if (rsdp == 0) {
        return 1;
    }
    acpi.rsdp_address = rsdp;

    if (find_root_table(rsdp, &root) != 0) {
        return -1;
    }
    acpi.root_address = root;

    fadt = find_table(rsdp, root, ACPI_FADT_SIGNATURE);
    if (fadt == 0) {
        return -1;
    }

    fadt_length = read_u32(fadt + 4u);
    if (fadt_length < ACPI_FADT_PM1B_CNT + 4u ||
        fadt_length > ACPI_TABLE_MAX_LENGTH) {
        return -1;
    }
    if (vmm_identity_range(fadt, fadt_length) == 0) {
        return -1;
    }
    if (checksum_ok(fadt, fadt_length) == 0) {
        return -1;
    }

    acpi.fadt_address = fadt;
    acpi.fadt_length = fadt_length;
    acpi.revision = read_u8(fadt + 8u);
    acpi.pm1a_cnt = read_u16(fadt + ACPI_FADT_PM1A_CNT);
    acpi.pm1b_cnt = read_u16(fadt + ACPI_FADT_PM1B_CNT);
    acpi.smi_cmd = read_u8(fadt + ACPI_FADT_SMI_CMD);
    acpi.acpi_enable = read_u8(fadt + ACPI_FADT_ACPI_ENABLE);

    if (acpi.revision >= 2u) {
        uint16_t xpm1a =
            fadt_pm1_port(fadt, fadt_length, ACPI_FADT_X_PM1A_CNT);
        uint16_t xpm1b =
            fadt_pm1_port(fadt, fadt_length, ACPI_FADT_X_PM1B_CNT);

        if (xpm1a != 0) {
            acpi.pm1a_cnt = xpm1a;
        }
        if (xpm1b != 0) {
            acpi.pm1b_cnt = xpm1b;
        }
    }

    dsdt = fadt_dsdt_address(fadt, fadt_length, acpi.revision);
    acpi.dsdt_address = dsdt;

    acpi.slp_typa = ACPI_DEFAULT_S5_TYPE;
    acpi.slp_typb = ACPI_DEFAULT_S5_TYPE;
    acpi.s5_found = 0;
    if (find_s5_types(rsdp, root, dsdt, &acpi.slp_typa,
                      &acpi.slp_typb) == 0) {
        acpi.s5_found = 1;
    }

    if (acpi.pm1a_cnt == 0) {
        acpi.pm1a_cnt = 0x604;
    }

    acpi.ready = 1;
    return 0;
}

int acpi_ready(void)
{
    return acpi.ready;
}

int acpi_s5_found(void)
{
    return acpi.s5_found;
}

static void acpi_reset_fallback(void)
{
    outb(0xCF9, 0x06);
    outb(0xCF9, 0x0E);
}

void acpi_poweroff(void)
{
    uint16_t value_a;
    uint16_t value_b;
    uint16_t pm1a = acpi.pm1a_cnt;

    if (acpi.ready == 0 || pm1a == 0) {
        uint16_t fallback = (uint16_t)(
            ((uint16_t)ACPI_DEFAULT_S5_TYPE << ACPI_SLP_TYP_SHIFT) |
            ACPI_PM1_CNT_SLP_EN);

        outw(0x604, fallback);
        outw(0xB004, fallback);
        outw(0x4004, fallback);
        acpi_reset_fallback();
        return;
    }

    value_a = (uint16_t)(((uint16_t)acpi.slp_typa << ACPI_SLP_TYP_SHIFT) |
                         ACPI_PM1_CNT_SLP_EN);
    value_b = (uint16_t)(((uint16_t)acpi.slp_typb << ACPI_SLP_TYP_SHIFT) |
                         ACPI_PM1_CNT_SLP_EN);

    serial_puts("RBOS_L4_ACPI_POWEROFF PM1A=");
    serial_write_hex(pm1a);
    serial_puts(" PM1B=");
    serial_write_hex(acpi.pm1b_cnt);
    serial_puts(" SLP_TYPA=");
    serial_write_hex(acpi.slp_typa);
    serial_puts(" SLP_TYPB=");
    serial_write_hex(acpi.slp_typb);
    serial_puts(" VALUE_A=");
    serial_write_hex(value_a);
    serial_puts("\n");
    serial_flush();

    if (acpi.smi_cmd != 0 && acpi.acpi_enable != 0 &&
        (inw(pm1a) & ACPI_PM1_CNT_SCI_EN) == 0) {
        outb(acpi.smi_cmd, acpi.acpi_enable);
        for (uint32_t spin = 0; spin < 100000u; ++spin) {
            if ((inw(pm1a) & ACPI_PM1_CNT_SCI_EN) != 0) {
                break;
            }
        }
    }

    outw(pm1a, value_a);
    if (acpi.pm1b_cnt != 0) {
        outw(acpi.pm1b_cnt, value_b);
    }

    /* Legacy i440fx/q35 PM1a control windows if firmware disagreed with FADT. */
    outw(0x604, value_a);
    outw(0xB004, value_b);
    outw(0x4004, value_b);

    if (acpi.s5_found == 0) {
        acpi_reset_fallback();
    }
}

static int acpi_aml_run(const uint8_t *bytes, uint32_t size,
                        uint8_t *slp_typa, uint8_t *slp_typb)
{
    static uint8_t table[ACPI_TABLE_HEADER_LENGTH + ACPI_AML_TEST_CAPACITY];
    uint32_t length;

    if (size > ACPI_AML_TEST_CAPACITY) {
        return -1;
    }

    for (uint32_t index = 0; index < ACPI_TABLE_HEADER_LENGTH; ++index) {
        table[index] = 0;
    }
    for (uint32_t index = 0; index < size; ++index) {
        table[ACPI_TABLE_HEADER_LENGTH + index] = bytes[index];
    }

    length = ACPI_TABLE_HEADER_LENGTH + size;
    return find_s5_in_table((uint64_t)(uintptr_t)table, length,
                            slp_typa, slp_typb);
}

static int acpi_aml_expect(const uint8_t *bytes, uint32_t size,
                           uint8_t slp_typa, uint8_t slp_typb)
{
    uint8_t actual_a;
    uint8_t actual_b;

    if (acpi_aml_run(bytes, size, &actual_a, &actual_b) != 0) {
        return -1;
    }
    if (actual_a != slp_typa || actual_b != slp_typb) {
        return -1;
    }

    return 0;
}

static int acpi_aml_reject(const uint8_t *bytes, uint32_t size)
{
    uint8_t actual_a;
    uint8_t actual_b;

    return acpi_aml_run(bytes, size, &actual_a, &actual_b) == 0 ? -1 : 0;
}

static int acpi_aml_selftest(void)
{
    static const uint8_t form_single[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x04u, 0x01u, 0x0Au, 0x03u
    };
    static const uint8_t form_rooted[] = {
        0x08u, 0x5Cu, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x06u, 0x02u, 0x0Au, 0x05u, 0x0Au, 0x06u
    };
    static const uint8_t form_multi[] = {
        0x08u, 0x2Fu, 0x02u, 0x5Fu, 0x53u, 0x42u, 0x5Fu,
        0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x06u, 0x02u, 0x0Au, 0x07u, 0x0Au, 0x01u
    };
    static const uint8_t form_dual_parent[] = {
        0x08u, 0x5Eu, 0x2Eu, 0x5Fu, 0x53u, 0x42u, 0x5Fu,
        0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x06u, 0x02u, 0x0Au, 0x02u, 0x0Au, 0x03u
    };
    static const uint8_t form_multi_parent[] = {
        0x08u, 0x5Eu, 0x2Fu, 0x03u,
        0x5Fu, 0x53u, 0x42u, 0x5Fu,
        0x5Fu, 0x53u, 0x43u, 0x5Fu,
        0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x06u, 0x02u, 0x0Au, 0x06u, 0x0Au, 0x07u
    };
    static const uint8_t form_zero_one[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x04u, 0x02u, 0x00u, 0x01u
    };
    static const uint8_t form_wide[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x0Au, 0x02u,
        0x0Bu, 0x09u, 0x00u,
        0x0Cu, 0x05u, 0x00u, 0x00u, 0x00u
    };
    static const uint8_t bad_no_package[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu, 0x0Au, 0x01u
    };
    static const uint8_t bad_zero_elements[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu, 0x12u, 0x02u, 0x00u
    };
    static const uint8_t bad_truncated_pkglen[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu, 0x12u, 0x45u
    };
    static const uint8_t bad_truncated_integer[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu, 0x12u, 0x03u, 0x01u, 0x0Au
    };
    static const uint8_t bad_package_overrun[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x0Fu, 0x01u, 0x0Au, 0x03u
    };
    static const uint8_t bad_truncated_nameseg[] = {
        0x08u, 0x5Cu, 0x5Fu, 0x53u, 0x35u
    };
    static const uint8_t bad_wrong_nameseg[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x58u,
        0x12u, 0x04u, 0x01u, 0x0Au, 0x03u
    };
    static const uint8_t bad_short_elements[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x04u, 0x02u, 0x0Au, 0x03u
    };

    if (acpi_aml_expect(form_single, sizeof(form_single), 3u, 3u) != 0 ||
        acpi_aml_expect(form_rooted, sizeof(form_rooted), 5u, 6u) != 0 ||
        acpi_aml_expect(form_multi, sizeof(form_multi), 7u, 1u) != 0 ||
        acpi_aml_expect(form_dual_parent, sizeof(form_dual_parent),
                        2u, 3u) != 0 ||
        acpi_aml_expect(form_multi_parent, sizeof(form_multi_parent),
                        6u, 7u) != 0 ||
        acpi_aml_expect(form_zero_one, sizeof(form_zero_one), 0u, 1u) != 0 ||
        acpi_aml_expect(form_wide, sizeof(form_wide), 1u, 5u) != 0) {
        return -1;
    }

    if (acpi_aml_reject(bad_no_package, sizeof(bad_no_package)) != 0 ||
        acpi_aml_reject(bad_zero_elements, sizeof(bad_zero_elements)) != 0 ||
        acpi_aml_reject(bad_truncated_pkglen,
                        sizeof(bad_truncated_pkglen)) != 0 ||
        acpi_aml_reject(bad_truncated_integer,
                        sizeof(bad_truncated_integer)) != 0 ||
        acpi_aml_reject(bad_package_overrun,
                        sizeof(bad_package_overrun)) != 0 ||
        acpi_aml_reject(bad_truncated_nameseg,
                        sizeof(bad_truncated_nameseg)) != 0 ||
        acpi_aml_reject(bad_wrong_nameseg,
                        sizeof(bad_wrong_nameseg)) != 0 ||
        acpi_aml_reject(bad_short_elements,
                        sizeof(bad_short_elements)) != 0) {
        return -1;
    }

    serial_puts("RBOS_L4_ACPI_AML_OK FORMS=7 MALFORMED=8\n");
    return 0;
}

static void acpi_test_zero(uint8_t *bytes, uint32_t size)
{
    for (uint32_t index = 0; index < size; ++index) {
        bytes[index] = 0;
    }
}

static void acpi_test_write_u16(uint8_t *address, uint16_t value)
{
    address[0] = (uint8_t)value;
    address[1] = (uint8_t)(value >> 8);
}

static void acpi_test_write_u32(uint8_t *address, uint32_t value)
{
    address[0] = (uint8_t)value;
    address[1] = (uint8_t)(value >> 8);
    address[2] = (uint8_t)(value >> 16);
    address[3] = (uint8_t)(value >> 24);
}

static void acpi_test_write_u64(uint8_t *address, uint64_t value)
{
    for (uint32_t index = 0; index < 8; ++index) {
        address[index] = (uint8_t)(value >> (index * 8u));
    }
}

static void acpi_test_header(uint8_t *table, const char *signature,
                             uint32_t length, uint8_t revision)
{
    acpi_test_zero(table, length);
    table[0] = (uint8_t)signature[0];
    table[1] = (uint8_t)signature[1];
    table[2] = (uint8_t)signature[2];
    table[3] = (uint8_t)signature[3];
    acpi_test_write_u32(table + 4u, length);
    table[8] = revision;
}

static void acpi_test_checksum(uint8_t *table, uint32_t length, int valid)
{
    uint8_t sum = 0;

    table[9] = 0;
    for (uint32_t index = 0; index < length; ++index) {
        sum = (uint8_t)(sum + table[index]);
    }
    table[9] = (uint8_t)(0u - (uint32_t)sum);

    if (valid == 0) {
        table[9] = (uint8_t)(table[9] ^ 0xA5u);
    }
}

static void acpi_test_rsdp(uint8_t *rsdp, uint64_t xsdt, uint32_t rsdt)
{
    uint8_t sum = 0;

    acpi_test_zero(rsdp, ACPI_RSDP_V2_LENGTH);
    rsdp[0] = 'R';
    rsdp[1] = 'S';
    rsdp[2] = 'D';
    rsdp[3] = ' ';
    rsdp[4] = 'P';
    rsdp[5] = 'T';
    rsdp[6] = 'R';
    rsdp[7] = ' ';
    rsdp[15] = 2;
    acpi_test_write_u32(rsdp + 16u, rsdt);
    acpi_test_write_u32(rsdp + 20u, ACPI_RSDP_V2_LENGTH);
    acpi_test_write_u64(rsdp + 24u, xsdt);

    for (uint32_t index = 0; index < ACPI_RSDP_V1_LENGTH; ++index) {
        sum = (uint8_t)(sum + rsdp[index]);
    }
    rsdp[8] = (uint8_t)(0u - (uint32_t)sum);

    sum = 0;
    for (uint32_t index = 0; index < ACPI_RSDP_V2_LENGTH; ++index) {
        sum = (uint8_t)(sum + rsdp[index]);
    }
    rsdp[32] = (uint8_t)(0u - (uint32_t)sum);
}

static int acpi_table_selftest(void)
{
    static uint8_t rsdp[ACPI_RSDP_V2_LENGTH];
    static uint8_t xsdt[ACPI_TABLE_HEADER_LENGTH + 8u * 2u];
    static uint8_t rsdt[ACPI_TABLE_HEADER_LENGTH + 4u * 2u];
    static uint8_t fadt[ACPI_FADT_X_PM1B_CNT + ACPI_GAS_LENGTH];
    static uint8_t dsdt[ACPI_TABLE_HEADER_LENGTH + 64u];
    static const uint8_t s5_aml[] = {
        0x08u, 0x5Fu, 0x53u, 0x35u, 0x5Fu,
        0x12u, 0x04u, 0x01u, 0x0Au, 0x03u
    };
    uint64_t rsdp_address = (uint64_t)(uintptr_t)rsdp;
    uint64_t xsdt_address = (uint64_t)(uintptr_t)xsdt;
    uint64_t rsdt_address = (uint64_t)(uintptr_t)rsdt;
    uint64_t fadt_address = (uint64_t)(uintptr_t)fadt;
    uint64_t dsdt_address = (uint64_t)(uintptr_t)dsdt;
    uint64_t root;
    uint64_t selected;
    uint8_t slp_typa;
    uint8_t slp_typb;

    acpi_test_header(fadt, ACPI_FADT_SIGNATURE, sizeof(fadt), 6);
    acpi_test_write_u32(fadt + ACPI_FADT_DSDT, (uint32_t)dsdt_address);
    acpi_test_write_u64(fadt + ACPI_FADT_X_DSDT, dsdt_address);
    acpi_test_write_u16(fadt + ACPI_FADT_PM1A_CNT, 0x604u);
    acpi_test_write_u16(fadt + ACPI_FADT_PM1B_CNT, 0x0u);
    fadt[ACPI_FADT_X_PM1A_CNT] = ACPI_GAS_SPACE_SYSTEM_IO;
    acpi_test_write_u64(fadt + ACPI_FADT_X_PM1A_CNT + 4u, 0x1804u);
    fadt[ACPI_FADT_X_PM1B_CNT] = ACPI_GAS_SPACE_SYSTEM_IO;
    acpi_test_write_u64(fadt + ACPI_FADT_X_PM1B_CNT + 4u, 0x0u);
    acpi_test_checksum(fadt, sizeof(fadt), 1);

    acpi_test_header(dsdt, ACPI_DSDT_SIGNATURE, sizeof(dsdt), 2);
    for (uint32_t index = 0; index < sizeof(s5_aml); ++index) {
        dsdt[ACPI_TABLE_HEADER_LENGTH + index] = s5_aml[index];
    }
    acpi_test_checksum(dsdt, sizeof(dsdt), 1);
    if (find_s5_types(0, 0, dsdt_address, &slp_typa, &slp_typb) != 0 ||
        slp_typa != 3u || slp_typb != 3u) {
        return -1;
    }
    acpi_test_checksum(dsdt, sizeof(dsdt), 0);
    if (find_s5_types(0, 0, dsdt_address, &slp_typa, &slp_typb) == 0) {
        return -1;
    }

    acpi_test_header(xsdt, ACPI_XSDT_SIGNATURE, sizeof(xsdt), 2);
    acpi_test_write_u64(xsdt + ACPI_TABLE_HEADER_LENGTH, fadt_address);
    acpi_test_checksum(xsdt, sizeof(xsdt), 0);
    acpi_test_header(rsdt, ACPI_RSDT_SIGNATURE, sizeof(rsdt), 2);
    acpi_test_write_u32(rsdt + ACPI_TABLE_HEADER_LENGTH,
                        (uint32_t)fadt_address);
    acpi_test_checksum(rsdt, sizeof(rsdt), 1);
    acpi_test_rsdp(rsdp, xsdt_address, (uint32_t)rsdt_address);
    if (find_root_table(rsdp_address, &root) != 0 ||
        root != rsdt_address) {
        return -1;
    }
    if (find_table(rsdp_address, root, ACPI_FADT_SIGNATURE) !=
        fadt_address) {
        return -1;
    }

    acpi_test_header(xsdt, ACPI_XSDT_SIGNATURE, sizeof(xsdt), 2);
    acpi_test_write_u64(xsdt + ACPI_TABLE_HEADER_LENGTH,
                        0x0000000100000000ULL);
    acpi_test_checksum(xsdt, sizeof(xsdt), 1);
    acpi_test_rsdp(rsdp, xsdt_address, (uint32_t)rsdt_address);
    if (find_root_table(rsdp_address, &root) != 0 ||
        root != xsdt_address) {
        return -1;
    }
    if (find_table(rsdp_address, root, ACPI_FADT_SIGNATURE) !=
        fadt_address) {
        return -1;
    }

    acpi_test_write_u64(fadt + ACPI_FADT_X_DSDT, 0x0000000100000000ULL);
    acpi_test_checksum(fadt, sizeof(fadt), 1);
    selected = fadt_dsdt_address(fadt_address, sizeof(fadt), 6);
    if (selected != dsdt_address) {
        return -1;
    }
    acpi_test_write_u32(fadt + ACPI_FADT_DSDT, 0xFFFFFFFFu);
    acpi_test_checksum(fadt, sizeof(fadt), 1);
    if (fadt_dsdt_address(fadt_address, sizeof(fadt), 6) != 0) {
        return -1;
    }

    if (fadt_pm1_port(fadt_address, sizeof(fadt),
                      ACPI_FADT_X_PM1A_CNT) != 0x1804u) {
        return -1;
    }
    if (fadt_pm1_port(fadt_address, sizeof(fadt),
                      ACPI_FADT_X_PM1B_CNT) != 0) {
        return -1;
    }

    serial_puts("RBOS_L4_ACPI_TABLE_OK XSDT_FALLBACK=1 HIGH_REJECT=1 "
                "DSDT_CHECKSUM=1 XDSDT_FALLBACK=1 XPM1=1\n");
    return 0;
}

int acpi_selftest(void)
{
    if (acpi.ready == 0) {
        serial_puts("RBOS_L4_ACPI_FAIL not_ready\n");
        return -1;
    }

    if (acpi_aml_selftest() != 0) {
        serial_puts("RBOS_L4_ACPI_FAIL aml_selftest\n");
        return -1;
    }

    if (acpi_table_selftest() != 0) {
        serial_puts("RBOS_L4_ACPI_FAIL table_selftest\n");
        return -1;
    }

    serial_puts("RBOS_L4_ACPI_FADT_OK REV=");
    serial_write_hex(acpi.revision);
    serial_puts(" LEN=");
    serial_write_hex(acpi.fadt_length);
    serial_puts(" PM1A=");
    serial_write_hex(acpi.pm1a_cnt);
    serial_puts(" PM1B=");
    serial_write_hex(acpi.pm1b_cnt);
    serial_puts(" SMI=");
    serial_write_hex(acpi.smi_cmd);
    serial_puts(" DSDT=");
    serial_write_hex(acpi.dsdt_address);
    serial_puts("\n");

    serial_puts("RBOS_L4_ACPI_S5_READY FOUND=");
    serial_write_hex(acpi.s5_found ? 1u : 0u);
    serial_puts(" SLP_TYPA=");
    serial_write_hex(acpi.slp_typa);
    serial_puts(" SLP_TYPB=");
    serial_write_hex(acpi.slp_typb);
    serial_puts(" SLP_EN=");
    serial_write_hex(ACPI_PM1_CNT_SLP_EN);
    serial_puts("\n");

    serial_puts("RBOS_L4_ACPI_OK RSDP=");
    serial_write_hex(acpi.rsdp_address);
    serial_puts(" FADT=");
    serial_write_hex(acpi.fadt_address);
    serial_puts(" PM1A=");
    serial_write_hex(acpi.pm1a_cnt);
    serial_puts(" PM1B=");
    serial_write_hex(acpi.pm1b_cnt);
    serial_puts(" SLP_TYPA=");
    serial_write_hex(acpi.slp_typa);
    serial_puts(" SLP_TYPB=");
    serial_write_hex(acpi.slp_typb);
    serial_puts("\n");

    return 0;
}
