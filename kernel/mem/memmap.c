#include "memmap.h"
#include "memutil.h"

#define MB2_BOOT_MAGIC 0x36D76289u
#define MB2_TAG_END 0u
#define MB2_TAG_MODULE 3u
#define MB2_TAG_BASIC_MEMINFO 4u
#define MB2_TAG_MMAP 6u
#define MB2_MEM_AVAILABLE 1u

static struct memmap_info memmap;

static uint64_t align_up_u64(uint64_t value, uint64_t alignment)
{
    uint64_t remainder = value % alignment;

    if (remainder == 0) {
        return value;
    }

    return value + alignment - remainder;
}

static void add_available(uint64_t base, uint64_t end)
{
    if (end <= base) {
        return;
    }
    if (memmap.available_count >= MEMMAP_MAX_REGIONS) {
        return;
    }

    memmap.available[memmap.available_count].base = base;
    memmap.available[memmap.available_count].end = end;
    memmap.available_count++;
    memmap.total_available += end - base;

    if (end > memmap.highest_address) {
        memmap.highest_address = end;
    }
}

static void add_reserved(uint64_t base, uint64_t end)
{
    if (end <= base) {
        return;
    }
    if (memmap.reserved_count >= MEMMAP_MAX_RESERVED) {
        return;
    }

    memmap.reserved[memmap.reserved_count].base = base;
    memmap.reserved[memmap.reserved_count].end = end;
    memmap.reserved_count++;
}

static void parse_mmap_tag(uintptr_t tag)
{
    const uint8_t *bytes = (const uint8_t *)tag;
    uint32_t entry_size = *(const uint32_t *)(bytes + 8);
    uint32_t tag_size = *(const uint32_t *)(bytes + 4);

    if (entry_size < 24) {
        return;
    }

    uintptr_t cursor = tag + 16;
    uintptr_t tag_end = tag + tag_size;

    while (cursor + entry_size <= tag_end) {
        const uint8_t *entry = (const uint8_t *)cursor;
        uint64_t base = *(const uint64_t *)(entry + 0);
        uint64_t length = *(const uint64_t *)(entry + 8);
        uint32_t type = *(const uint32_t *)(entry + 16);

        if (type == MB2_MEM_AVAILABLE && length > 0) {
            add_available(base, base + length);
        }

        cursor += entry_size;
    }
}

int memmap_parse(uint32_t magic, uintptr_t info)
{
    memset(&memmap, 0, sizeof(memmap));

    if (magic != MB2_BOOT_MAGIC || info == 0) {
        return -1;
    }

    uint32_t total_size = *(const uint32_t *)info;
    if (total_size < 16) {
        return -1;
    }

    uintptr_t info_end = info + total_size;
    uintptr_t cursor = info + 8;
    int have_basic = 0;
    uint64_t basic_lower = 0;
    uint64_t basic_upper = 0;

    while (cursor + 8 <= info_end) {
        const uint32_t *tag = (const uint32_t *)cursor;
        uint32_t type = tag[0];
        uint32_t size = tag[1];

        if (type == MB2_TAG_END) {
            break;
        }
        if (size < 8 || cursor + size > info_end) {
            return -1;
        }

        if (type == MB2_TAG_MMAP) {
            parse_mmap_tag(cursor);
        } else if (type == MB2_TAG_BASIC_MEMINFO) {
            have_basic = 1;
            basic_lower = tag[2];
            basic_upper = tag[3];
        } else if (type == MB2_TAG_MODULE) {
            uint32_t module_start = tag[2];
            uint32_t module_end = tag[3];
            add_reserved(module_start, module_end);
        }

        cursor = (uintptr_t)align_up_u64((uint64_t)(cursor + size), 8);
    }

    if (memmap.available_count == 0 && have_basic) {
        uint64_t lower_end = basic_lower * 1024ULL;
        uint64_t upper_base = 0x100000ULL;
        uint64_t upper_end = upper_base + basic_upper * 1024ULL;

        add_available(0, lower_end);
        add_available(upper_base, upper_end);
    }

    add_reserved(info, info_end);

    if (memmap.available_count == 0) {
        return -1;
    }

    return 0;
}

const struct memmap_info *memmap_get(void)
{
    return &memmap;
}
