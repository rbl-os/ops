#include "elf.h"

#include "memutil.h"
#include "pmm.h"
#include "vfs.h"
#include "vmm.h"

#define ELF_MAGIC_0 0x7Fu
#define ELF_MAGIC_1 'E'
#define ELF_MAGIC_2 'L'
#define ELF_MAGIC_3 'F'

#define ELFCLASS64 2u
#define ELFDATA2LSB 1u
#define EV_CURRENT 1u
#define ET_EXEC 2u
#define EM_X86_64 62u
#define PT_LOAD 1u

#define PF_X 1u
#define PF_W 2u
#define PF_R 4u

#define ELF64_MAX_PROGRAM_HEADERS 32u

/*
 * Every address accepted by the loader must live in the lower canonical
 * user window.  Bits above bit 47 must be zero for a lower-half address,
 * and the window ends exactly at the 48-bit canonical boundary.
 */
#define ELF64_USER_VA_LIMIT (1ULL << 47)
#define ELF64_PAGE_MASK (~(uint64_t)(VMM_PAGE_SIZE - 1u))

struct elf64_ehdr {
    uint8_t e_ident[16];
    uint16_t e_type;
    uint16_t e_machine;
    uint32_t e_version;
    uint64_t e_entry;
    uint64_t e_phoff;
    uint64_t e_shoff;
    uint32_t e_flags;
    uint16_t e_ehsize;
    uint16_t e_phentsize;
    uint16_t e_phnum;
    uint16_t e_shentsize;
    uint16_t e_shnum;
    uint16_t e_shstrndx;
} __attribute__((packed));

struct elf64_phdr {
    uint32_t p_type;
    uint32_t p_flags;
    uint64_t p_offset;
    uint64_t p_vaddr;
    uint64_t p_paddr;
    uint64_t p_filesz;
    uint64_t p_memsz;
    uint64_t p_align;
} __attribute__((packed));

static uint64_t align_down_page(uint64_t value)
{
    return value & ELF64_PAGE_MASK;
}

static int align_up_page_checked(uint64_t value, uint64_t *out)
{
    if (value > UINT64_MAX - (VMM_PAGE_SIZE - 1u)) {
        return -1;
    }

    *out = (value + VMM_PAGE_SIZE - 1u) & ELF64_PAGE_MASK;
    return 0;
}

static int canonical_address(uint64_t address)
{
    uint64_t top = address >> 47;

    return top == 0 || top == 0x1FFFFULL;
}

static int user_address_ok(uint64_t address)
{
    return address >= VMM_PAGE_SIZE && address < ELF64_USER_VA_LIMIT &&
           canonical_address(address) != 0;
}

static int user_range_ok(uint64_t address, uint64_t length)
{
    if (length == 0) {
        return user_address_ok(address);
    }
    if (length > ELF64_USER_VA_LIMIT) {
        return 0;
    }
    if (address >= ELF64_USER_VA_LIMIT) {
        return 0;
    }
    if (address > ELF64_USER_VA_LIMIT - length) {
        return 0;
    }
    return user_address_ok(address);
}

/*
 * Validate a page-aligned range that the loader owns.  Ranges below the
 * identity-map boundary are rejected because the VMM backs them with kernel
 * huge pages; tearing them down would unmap kernel memory or free unrelated
 * identity frames.
 */
static int mapped_page_range_ok(uint64_t base, uint32_t pages,
                                uint32_t max_pages)
{
    uint64_t bytes;

    if (pages > max_pages) {
        return 0;
    }
    if ((base & (VMM_PAGE_SIZE - 1u)) != 0) {
        return 0;
    }
    if (base < ELF64_MIN_IMAGE_BASE || base >= ELF64_USER_VA_LIMIT) {
        return 0;
    }
    if (!canonical_address(base)) {
        return 0;
    }
    bytes = (uint64_t)pages * VMM_PAGE_SIZE;
    if (base > ELF64_USER_VA_LIMIT - bytes) {
        return 0;
    }
    return 1;
}

static int range_ok(uint64_t offset, uint64_t length, uint32_t image_length)
{
    if (offset > image_length) {
        return 0;
    }
    if (length > (uint64_t)image_length - offset) {
        return 0;
    }
    return 1;
}

int elf64_parse(const void *image, uint32_t length, struct elf64_image *out)
{
    const uint8_t *bytes = (const uint8_t *)image;
    const struct elf64_ehdr *header;
    uint64_t base = ~0ULL;
    uint64_t end = 0;
    uint16_t loads = 0;

    if (image == 0 || out == 0) {
        return -1;
    }

    memset(out, 0, sizeof(*out));

    if (length < sizeof(struct elf64_ehdr)) {
        return -2;
    }

    if (bytes[0] != ELF_MAGIC_0 || bytes[1] != ELF_MAGIC_1 ||
        bytes[2] != ELF_MAGIC_2 || bytes[3] != ELF_MAGIC_3) {
        return -3;
    }
    if (bytes[4] != ELFCLASS64 || bytes[5] != ELFDATA2LSB ||
        bytes[6] != EV_CURRENT) {
        return -4;
    }

    header = (const struct elf64_ehdr *)image;
    if (header->e_type != ET_EXEC || header->e_machine != EM_X86_64 ||
        header->e_version != EV_CURRENT) {
        return -5;
    }
    if (header->e_ehsize != sizeof(struct elf64_ehdr)) {
        return -6;
    }
    if (header->e_phentsize != sizeof(struct elf64_phdr)) {
        return -7;
    }
    if (header->e_phnum == 0 || header->e_phnum > ELF64_MAX_PROGRAM_HEADERS) {
        return -8;
    }
    if (!range_ok(header->e_phoff,
                  (uint64_t)header->e_phnum * sizeof(struct elf64_phdr),
                  length)) {
        return -9;
    }

    for (uint16_t index = 0; index < header->e_phnum; ++index) {
        const struct elf64_phdr *phdr =
            (const struct elf64_phdr *)(bytes + header->e_phoff +
                                        (uint64_t)index *
                                            sizeof(struct elf64_phdr));
        struct elf64_segment *segment;
        uint64_t segment_last;
        uint64_t segment_start;
        uint64_t segment_end;

        if (phdr->p_type != PT_LOAD) {
            continue;
        }
        if (loads >= ELF64_MAX_LOAD_SEGMENTS) {
            return -10;
        }
        if (phdr->p_filesz > phdr->p_memsz) {
            return -11;
        }
        if (!range_ok(phdr->p_offset, phdr->p_filesz, length)) {
            return -12;
        }
        if (phdr->p_memsz == 0) {
            continue;
        }
        if ((phdr->p_flags & (PF_W | PF_X)) == (PF_W | PF_X)) {
            return -25;
        }
        if (phdr->p_vaddr > ~0ULL - phdr->p_memsz) {
            return -13;
        }
        if (phdr->p_align > 1 &&
            (phdr->p_align & (phdr->p_align - 1u)) != 0) {
            return -14;
        }
        if (phdr->p_align > 1 &&
            ((phdr->p_vaddr - phdr->p_offset) & (phdr->p_align - 1u)) != 0) {
            return -15;
        }

        /*
         * Validate the raw range before rounding the end up so a crafted
         * p_vaddr/p_memsz pair cannot wrap align_up_page() and escape the
         * address-window checks below.
         */
        segment_last = phdr->p_vaddr + phdr->p_memsz;
        if (segment_last > UINT64_MAX - (VMM_PAGE_SIZE - 1u)) {
            return -20;
        }
        if (!user_range_ok(phdr->p_vaddr, phdr->p_memsz)) {
            return -21;
        }
        if (align_up_page_checked(segment_last, &segment_end) != 0) {
            return -22;
        }

        segment_start = align_down_page(phdr->p_vaddr);
        if (segment_end <= segment_start ||
            segment_end > ELF64_USER_VA_LIMIT) {
            return -23;
        }

        segment = &out->loads[loads];
        segment->offset = phdr->p_offset;
        segment->vaddr = phdr->p_vaddr;
        segment->filesz = phdr->p_filesz;
        segment->memsz = phdr->p_memsz;
        segment->align = phdr->p_align;
        segment->flags = phdr->p_flags;

        if (segment_start < base) {
            base = segment_start;
        }
        if (segment_end > end) {
            end = segment_end;
        }
        ++loads;
    }

    if (loads == 0) {
        return -16;
    }
    if (end <= base) {
        return -17;
    }
    if (base < ELF64_MIN_IMAGE_BASE) {
        return -28;
    }
    if ((end - base) / VMM_PAGE_SIZE > ELF64_MAX_IMAGE_PAGES) {
        return -18;
    }
    if (!user_address_ok(header->e_entry)) {
        return -24;
    }
    if (header->e_entry < base || header->e_entry >= end) {
        return -19;
    }

    /*
     * The entry point must be backed by an executable PT_LOAD segment, not
     * merely sit somewhere in the image range.  An entry in an RW segment or
     * an inter-segment hole would fault under NX (or run from writable data).
     */
    {
        int entry_executable = 0;

        for (uint16_t index = 0; index < loads; ++index) {
            const struct elf64_segment *segment = &out->loads[index];

            if ((segment->flags & PF_X) != 0 &&
                header->e_entry >= segment->vaddr &&
                header->e_entry - segment->vaddr < segment->memsz) {
                entry_executable = 1;
                break;
            }
        }
        if (entry_executable == 0) {
            return -26;
        }
    }

    /*
     * Two segments may share a page only when their permissions are
     * compatible.  An RX page overlapping an RW page would otherwise be
     * mapped writable and executable at the same time.
     */
    for (uint16_t left = 0; left < loads; ++left) {
        uint64_t left_start = align_down_page(out->loads[left].vaddr);
        uint64_t left_end;

        if (align_up_page_checked(out->loads[left].vaddr +
                                      out->loads[left].memsz,
                                  &left_end) != 0) {
            continue;
        }
        for (uint16_t right = (uint16_t)(left + 1u); right < loads; ++right) {
            uint64_t right_start = align_down_page(out->loads[right].vaddr);
            uint64_t right_end;

            if (align_up_page_checked(out->loads[right].vaddr +
                                          out->loads[right].memsz,
                                      &right_end) != 0) {
                continue;
            }
            if (left_end <= right_start || right_end <= left_start) {
                continue;
            }
            if ((((out->loads[left].flags & PF_W) != 0) &&
                 ((out->loads[right].flags & PF_X) != 0)) ||
                (((out->loads[left].flags & PF_X) != 0) &&
                 ((out->loads[right].flags & PF_W) != 0))) {
                return -27;
            }
        }
    }

    out->entry = header->e_entry;
    out->base = base;
    out->end = end;
    out->size = end - base;
    out->type = header->e_type;
    out->machine = header->e_machine;
    out->segments = loads;

    return 0;
}

static void release_page_range(uint64_t base, uint32_t pages)
{
    for (uint32_t index = 0; index < pages; ++index) {
        uint64_t virt = base + (uint64_t)index * VMM_PAGE_SIZE;
        uint64_t phys = 0;

        if (vmm_translate(virt, &phys) != 0) {
            (void)pmm_free_frame(phys & ~(VMM_PAGE_SIZE - 1u));
        }
        (void)vmm_unmap_page(virt);
    }
}

static void release_mapped_pages(struct elf64_process *process)
{
    release_page_range(process->base, process->pages);
    process->pages = 0;
}

static void release_stack_pages(struct elf64_process *process)
{
    release_page_range(process->stack.base, process->stack.pages);
    process->stack.pages = 0;
}

int elf64_load_process(const void *image, uint32_t length,
                       const struct elf64_image *parsed,
                       struct elf64_process *out)
{
    const uint8_t *bytes = (const uint8_t *)image;
    uint32_t pages;

    if (image == 0 || parsed == 0 || out == 0) {
        return -1;
    }

    memset(out, 0, sizeof(*out));

    if (parsed->size == 0 || (parsed->size % VMM_PAGE_SIZE) != 0 ||
        parsed->end <= parsed->base ||
        parsed->size != parsed->end - parsed->base ||
        parsed->size > (uint64_t)ELF64_MAX_IMAGE_PAGES * VMM_PAGE_SIZE ||
        parsed->segments == 0 ||
        parsed->segments > ELF64_MAX_LOAD_SEGMENTS) {
        return -2;
    }
    if (!user_address_ok(parsed->entry) || !user_address_ok(parsed->base) ||
        parsed->base >= ELF64_USER_VA_LIMIT ||
        parsed->end > ELF64_USER_VA_LIMIT) {
        return -2;
    }

    out->entry = parsed->entry;
    out->base = parsed->base;
    out->size = parsed->size;

    pages = (uint32_t)(parsed->size / VMM_PAGE_SIZE);
    if (pages == 0 || pages > ELF64_MAX_IMAGE_PAGES) {
        memset(out, 0, sizeof(*out));
        return -3;
    }

    for (uint32_t index = 0; index < pages; ++index) {
        uint64_t virt = parsed->base + (uint64_t)index * VMM_PAGE_SIZE;
        uint64_t phys = pmm_alloc_frame();

        if (phys == 0) {
            release_mapped_pages(out);
            memset(out, 0, sizeof(*out));
            return -4;
        }

        memset((void *)(uintptr_t)phys, 0, VMM_PAGE_SIZE);
        if (vmm_map_page(virt, phys, VMM_FLAG_WRITABLE | VMM_FLAG_USER) != 0) {
            (void)pmm_free_frame(phys);
            release_mapped_pages(out);
            memset(out, 0, sizeof(*out));
            return -5;
        }
        out->pages = index + 1u;
    }

    for (uint16_t index = 0; index < parsed->segments; ++index) {
        const struct elf64_segment *segment = &parsed->loads[index];

        if (segment->filesz == 0) {
            continue;
        }
        if (!range_ok(segment->offset, segment->filesz, length)) {
            release_mapped_pages(out);
            memset(out, 0, sizeof(*out));
            return -6;
        }
        /*
         * Never trust a segment that was handed to us without passing
         * through the parser's address-window validation.
         */
        if (segment->vaddr < parsed->base || segment->vaddr >= parsed->end ||
            segment->filesz > parsed->end - segment->vaddr) {
            release_mapped_pages(out);
            memset(out, 0, sizeof(*out));
            return -7;
        }
        memcpy((void *)(uintptr_t)segment->vaddr,
               bytes + segment->offset, (size_t)segment->filesz);
    }

    /*
     * The pages were mapped writable so the image could be copied in.  Apply
     * per-page protections now that no further writes are required.
     */
    for (uint32_t page_index = 0; page_index < pages; ++page_index) {
        uint64_t virt = parsed->base + (uint64_t)page_index * VMM_PAGE_SIZE;
        uint64_t flags = VMM_FLAG_USER;
        int executable = 0;

        for (uint16_t segment_index = 0;
             segment_index < parsed->segments; ++segment_index) {
            const struct elf64_segment *segment =
                &parsed->loads[segment_index];
            uint64_t segment_start;
            uint64_t segment_end;

            if (segment->memsz == 0 ||
                segment->vaddr > ~0ULL - segment->memsz) {
                continue;
            }
            if (align_up_page_checked(segment->vaddr + segment->memsz,
                                      &segment_end) != 0) {
                continue;
            }
            segment_start = align_down_page(segment->vaddr);
            if (segment_end <= segment_start ||
                virt < segment_start || virt >= segment_end) {
                continue;
            }

            if ((segment->flags & PF_W) != 0) {
                flags |= VMM_FLAG_WRITABLE;
            }
            if ((segment->flags & PF_X) != 0) {
                executable = 1;
            }
        }

        if (executable != 0) {
            flags &= ~VMM_FLAG_WRITABLE;
        } else if (vmm_nx_supported() != 0) {
            flags |= VMM_FLAG_NX;
        }
        if (vmm_protect_page(virt, flags) != 0) {
            release_mapped_pages(out);
            memset(out, 0, sizeof(*out));
            return -8;
        }
    }

    return 0;
}

static int count_vector(const char *const vector[], uint32_t limit,
                        uint32_t *out_count)
{
    uint32_t count = 0;

    if (vector != 0) {
        while (vector[count] != 0) {
            if (count >= limit) {
                return -1;
            }
            ++count;
        }
    }

    *out_count = count;
    return 0;
}

static int string_table_bytes(const char *const vector[], uint32_t count,
                              uint64_t *out_bytes)
{
    uint64_t total = *out_bytes;

    for (uint32_t index = 0; index < count; ++index) {
        uint64_t length = 0;

        if (vector[index] == 0) {
            return -1;
        }
        while (vector[index][length] != '\0') {
            ++length;
        }
        if (length + 1u > UINT32_MAX) {
            return -1;
        }
        if (total > UINT64_MAX - (length + 1u)) {
            return -1;
        }
        total += length + 1u;
    }

    *out_bytes = total;
    return 0;
}

static void store_u64(uint8_t *address, uint64_t value)
{
    memcpy(address, &value, sizeof(value));
}

int elf64_build_stack(struct elf64_process *process,
                      const char *const argv[],
                      const char *const envp[])
{
    uint32_t argc = 0;
    uint32_t envc = 0;
    uint64_t string_bytes = 0;
    uint64_t array_bytes;
    uint64_t data_bytes;
    uint64_t headroom_bytes;
    uint64_t needed_bytes;
    uint64_t image_end;
    uint64_t stack_top;
    uint64_t stack_base;
    uint64_t cursor;
    uint64_t array_start;
    uint64_t arg_addresses[ELF64_MAX_ARGS];
    uint64_t env_addresses[ELF64_MAX_ENVS];
    uint32_t pages;
    uint8_t *stack;

    if (process == 0) {
        return -1;
    }
    if (count_vector(argv, ELF64_MAX_ARGS, &argc) != 0) {
        return -2;
    }
    if (count_vector(envp, ELF64_MAX_ENVS, &envc) != 0) {
        return -3;
    }
    if (string_table_bytes(argv, argc, &string_bytes) != 0) {
        return -4;
    }
    if (string_table_bytes(envp, envc, &string_bytes) != 0) {
        return -5;
    }

    array_bytes = ((uint64_t)argc + (uint64_t)envc + 3ULL) * sizeof(uint64_t);
    if (string_bytes > UINT64_MAX - 16ULL - array_bytes) {
        return -6;
    }
    data_bytes = string_bytes + 16ULL + array_bytes;
    headroom_bytes = (uint64_t)ELF64_MIN_STACK_HEADROOM_PAGES * VMM_PAGE_SIZE;
    if (data_bytes > UINT64_MAX - headroom_bytes) {
        return -6;
    }
    needed_bytes = data_bytes + headroom_bytes;
    if (needed_bytes >
        (uint64_t)ELF64_MAX_STACK_PAGES * VMM_PAGE_SIZE) {
        return -6;
    }
    pages = (uint32_t)((needed_bytes + VMM_PAGE_SIZE - 1u) / VMM_PAGE_SIZE);
    if (pages == 0) {
        pages = 1;
    }
    if (pages > ELF64_MAX_STACK_PAGES) {
        return -6;
    }

    /*
     * The stack is placed immediately above the image.  Keeping it out of
     * the identity-mapped low range means an image based exactly at the
     * 4 GiB boundary is still executable, and placing it above the image
     * avoids ever overlapping the loaded segments.
     */
    if (!user_address_ok(process->base) ||
        (process->base & (VMM_PAGE_SIZE - 1u)) != 0) {
        return -7;
    }
    if (process->size > ELF64_USER_VA_LIMIT - process->base) {
        return -7;
    }
    image_end = process->base + process->size;
    if (align_up_page_checked(image_end, &stack_base) != 0) {
        return -7;
    }
    if (!mapped_page_range_ok(stack_base, pages, ELF64_MAX_STACK_PAGES)) {
        return -8;
    }
    stack_top = stack_base + (uint64_t)pages * VMM_PAGE_SIZE;

    /*
     * Rebuilding a stack must reclaim the previous mapping instead of
     * leaking it.  Refuse to touch a descriptor whose existing stack does
     * not describe a loader-owned mapping.
     */
    if (process->stack.pages != 0) {
        if (!mapped_page_range_ok(process->stack.base, process->stack.pages,
                                  ELF64_MAX_STACK_PAGES)) {
            return -9;
        }
        release_stack_pages(process);
    }

    process->stack.base = stack_base;
    process->stack.top = stack_top;
    process->stack.pages = 0;
    process->stack.initial_rsp = 0;
    process->stack.argc = 0;
    process->stack.envc = 0;

    for (uint32_t index = 0; index < pages; ++index) {
        uint64_t virt = stack_base + (uint64_t)index * VMM_PAGE_SIZE;
        uint64_t phys = pmm_alloc_frame();

        if (phys == 0) {
            release_stack_pages(process);
            return -10;
        }
        memset((void *)(uintptr_t)phys, 0, VMM_PAGE_SIZE);
        uint64_t stack_flags = VMM_FLAG_WRITABLE | VMM_FLAG_USER;
        if (vmm_nx_supported() != 0) {
            stack_flags |= VMM_FLAG_NX;
        }
        if (vmm_map_page(virt, phys, stack_flags) != 0) {
            (void)pmm_free_frame(phys);
            release_stack_pages(process);
            return -11;
        }
        process->stack.pages = index + 1u;
    }

    stack = (uint8_t *)(uintptr_t)stack_base;
    cursor = stack_top;

    for (uint32_t index = 0; index < argc; ++index) {
        uint64_t length = 0;

        while (argv[index][length] != '\0') {
            ++length;
        }
        cursor -= length + 1u;
        if (cursor < stack_base) {
            release_stack_pages(process);
            return -12;
        }
        memcpy((uint8_t *)(uintptr_t)cursor, argv[index], (size_t)length + 1u);
        arg_addresses[index] = cursor;
    }

    for (uint32_t index = 0; index < envc; ++index) {
        uint64_t length = 0;

        while (envp[index][length] != '\0') {
            ++length;
        }
        cursor -= length + 1u;
        if (cursor < stack_base) {
            release_stack_pages(process);
            return -13;
        }
        memcpy((uint8_t *)(uintptr_t)cursor, envp[index], (size_t)length + 1u);
        env_addresses[index] = cursor;
    }

    cursor &= ~(uint64_t)0xFULL;
    if (cursor < stack_base + array_bytes) {
        release_stack_pages(process);
        return -14;
    }
    array_start = (cursor - array_bytes) & ~(uint64_t)0xFULL;
    if (array_start < stack_base ||
        array_start + array_bytes > stack_top) {
        release_stack_pages(process);
        return -15;
    }
    if (array_start < stack_base + headroom_bytes) {
        release_stack_pages(process);
        return -16;
    }

    cursor = array_start;
    store_u64(stack + (cursor - stack_base), (uint64_t)argc);
    cursor += sizeof(uint64_t);
    for (uint32_t index = 0; index < argc; ++index) {
        store_u64(stack + (cursor - stack_base), arg_addresses[index]);
        cursor += sizeof(uint64_t);
    }
    store_u64(stack + (cursor - stack_base), 0);
    cursor += sizeof(uint64_t);
    for (uint32_t index = 0; index < envc; ++index) {
        store_u64(stack + (cursor - stack_base), env_addresses[index]);
        cursor += sizeof(uint64_t);
    }
    store_u64(stack + (cursor - stack_base), 0);
    cursor += sizeof(uint64_t);

    if (cursor > stack_top) {
        release_stack_pages(process);
        return -17;
    }

    process->stack.initial_rsp = array_start;
    process->stack.argc = argc;
    process->stack.envc = envc;
    return 0;
}

int elf64_execve_with_buffer(struct vfs *vfs, const char *path,
                             const char *const argv[],
                             const char *const envp[],
                             struct elf64_process *out, void *image_buffer,
                             uint32_t capacity)
{
    struct elf64_image parsed;
    struct vfs_stat stat;
    uint32_t length = 0;

    if (out == 0) {
        return -1;
    }

    /*
     * Clear the caller's process descriptor before any failure can return.
     * A caller that poisons or reuses *out must never be left with stale
     * page counts that elf64_unload_process() would later act on.
     */
    memset(out, 0, sizeof(*out));

    if (vfs == 0 || path == 0 || image_buffer == 0 || capacity == 0) {
        return -1;
    }

    if (vfs_stat(vfs, path, &stat) != 0) {
        return -2;
    }
    if (stat.type != VFS_NODE_FILE) {
        return -3;
    }
    if (stat.size == 0) {
        return -4;
    }
    if (stat.size > capacity) {
        return -5;
    }
    if (vfs_read_file(vfs, path, image_buffer, capacity, &length) != 0) {
        return -6;
    }
    if ((uint64_t)length != stat.size) {
        return -7;
    }
    if (elf64_parse(image_buffer, length, &parsed) != 0) {
        return -8;
    }
    if (elf64_load_process(image_buffer, length, &parsed, out) != 0) {
        return -9;
    }
    if (elf64_build_stack(out, argv, envp) != 0) {
        (void)elf64_unload_process(out);
        return -10;
    }

    return 0;
}

int elf64_execve(struct vfs *vfs, const char *path,
                 const char *const argv[], const char *const envp[],
                 struct elf64_process *out)
{
    static uint8_t image[ELF64_EXEC_IMAGE_CAPACITY];
    static int busy;
    int result;

    if (out == 0) {
        return -1;
    }
    memset(out, 0, sizeof(*out));

    if (vfs == 0 || path == 0) {
        return -1;
    }

    /*
     * The compatibility entry point owns a single static image buffer.  A
     * nested exec attempt must fail cleanly instead of corrupting the image
     * that the outer exec is still parsing.
     */
    if (busy != 0) {
        return -11;
    }
    busy = 1;
    result = elf64_execve_with_buffer(vfs, path, argv, envp, out, image,
                                      sizeof(image));
    busy = 0;

    if (result != 0) {
        memset(out, 0, sizeof(*out));
    }
    return result;
}

int elf64_unload_process(struct elf64_process *process)
{
    if (process == 0) {
        return -1;
    }
    if (process->pages > ELF64_MAX_IMAGE_PAGES ||
        process->stack.pages > ELF64_MAX_STACK_PAGES) {
        memset(process, 0, sizeof(*process));
        return -2;
    }

    /*
     * Validate both ranges before releasing anything.  A descriptor forged
     * with a plausible page count but a kernel or identity base must not be
     * allowed to tear down unrelated mappings or free identity frames.
     */
    if (process->pages != 0 &&
        !mapped_page_range_ok(process->base, process->pages,
                              ELF64_MAX_IMAGE_PAGES)) {
        memset(process, 0, sizeof(*process));
        return -3;
    }
    if (process->stack.pages != 0 &&
        !mapped_page_range_ok(process->stack.base, process->stack.pages,
                              ELF64_MAX_STACK_PAGES)) {
        memset(process, 0, sizeof(*process));
        return -4;
    }

    release_mapped_pages(process);
    release_stack_pages(process);
    memset(process, 0, sizeof(*process));
    return 0;
}
