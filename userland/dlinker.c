#include "dlinker.h"

#include "memutil.h"
#include "pmm.h"
#include "ulib.h"
#include "vfs.h"
#include "vmm.h"

#define DL_EI_NIDENT 16
#define DL_ET_EXEC 2u
#define DL_ET_DYN 3u
#define DL_EM_X86_64 62u
#define DL_PT_LOAD 1u
#define DL_PT_DYNAMIC 2u
#define DL_SHN_UNDEF 0u
#define DL_STB_LOCAL 0u
#define DL_STB_GLOBAL 1u
#define DL_STB_WEAK 2u

#define DL_DT_NULL 0
#define DL_DT_NEEDED 1
#define DL_DT_PLTRELSZ 2
#define DL_DT_PLTGOT 3
#define DL_DT_HASH 4
#define DL_DT_STRTAB 5
#define DL_DT_SYMTAB 6
#define DL_DT_RELA 7
#define DL_DT_RELASZ 8
#define DL_DT_RELAENT 9
#define DL_DT_STRSZ 10
#define DL_DT_SYMENT 11
#define DL_DT_SONAME 14
#define DL_DT_PLTREL 20
#define DL_DT_JMPREL 23
#define DL_DT_FLAGS 30
#define DL_DT_FLAGS_1 0x6ffffffb

#define DL_DT_RELA_VALUE 7

#define DL_DF_BIND_NOW 0x8u
#define DL_DF_1_NOW 0x1u

#define DL_R_NONE 0u
#define DL_R_64 1u
#define DL_R_PC32 2u
#define DL_R_COPY 5u
#define DL_R_GLOB_DAT 6u
#define DL_R_RELATIVE 8u
#define DL_R_32 10u
#define DL_R_32S 11u
#define DL_R_IRELATIVE 37u

struct dl_ehdr {
    uint8_t e_ident[DL_EI_NIDENT];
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

struct dl_phdr {
    uint32_t p_type;
    uint32_t p_flags;
    uint64_t p_offset;
    uint64_t p_vaddr;
    uint64_t p_paddr;
    uint64_t p_filesz;
    uint64_t p_memsz;
    uint64_t p_align;
} __attribute__((packed));

struct dl_dyn {
    int64_t d_tag;
    uint64_t d_val;
} __attribute__((packed));

static uint64_t dl_align_down(uint64_t value)
{
    return value & ~(uint64_t)(VMM_PAGE_SIZE - 1u);
}

static uint64_t dl_align_up(uint64_t value)
{
    return (value + VMM_PAGE_SIZE - 1u) & ~(uint64_t)(VMM_PAGE_SIZE - 1u);
}

static int dl_range_ok(uint64_t offset, uint64_t length, uint32_t capacity)
{
    if (offset > capacity) {
        return 0;
    }
    if (length > (uint64_t)capacity - offset) {
        return 0;
    }
    return 1;
}

static int dl_buffer_in_object(const struct dl_object *object, uint64_t address,
                               uint64_t length)
{
    if (address < object->load_start || address > object->load_end) {
        return 0;
    }
    if (length > object->load_end - address) {
        return 0;
    }
    return 1;
}

static void dl_copy_string(char *destination, const char *source, uint32_t limit)
{
    uint32_t index = 0;

    if (destination == 0 || source == 0 || limit == 0) {
        return;
    }
    while (source[index] != '\0' && index + 1u < limit) {
        destination[index] = source[index];
        ++index;
    }
    destination[index] = '\0';
}

static void dl_derive_name(const char *path, char *out, uint32_t limit)
{
    const char *base = path;

    if (path == 0 || out == 0 || limit == 0) {
        return;
    }
    for (const char *cursor = path; *cursor != '\0'; ++cursor) {
        if (*cursor == '/') {
            base = cursor + 1;
        }
    }
    dl_copy_string(out, base, limit);
}

static void dl_teardown_object(struct dl_object *object)
{
    for (uint32_t index = 0; index < object->pages; ++index) {
        uint64_t phys = 0;

        if (vmm_translate(object->page_addr[index], &phys) != 0) {
            (void)pmm_free_frame(phys & ~(VMM_PAGE_SIZE - 1u));
        }
        (void)vmm_unmap_page(object->page_addr[index]);
    }
    object->pages = 0;
    object->used = 0;
}

static int dl_collect_dynamic(struct dl_object *object,
                              const struct dl_phdr *dynamic)
{
    const struct dl_dyn *entries;
    uint64_t count;
    uint64_t strtab = 0;
    uint64_t symtab = 0;
    uint64_t hash = 0;
    uint64_t rela = 0;
    uint64_t jmprel = 0;
    uint64_t pltgot = 0;

    object->dynamic_addr = object->bias + dynamic->p_vaddr;
    if (!dl_buffer_in_object(object, object->dynamic_addr,
                             dynamic->p_memsz)) {
        return -1;
    }

    entries = (const struct dl_dyn *)(uintptr_t)object->dynamic_addr;
    count = dynamic->p_memsz / sizeof(struct dl_dyn);

    for (uint64_t index = 0; index < count; ++index) {
        const struct dl_dyn *entry = &entries[index];

        if (entry->d_tag == DL_DT_NULL) {
            break;
        }
        switch (entry->d_tag) {
        case DL_DT_STRTAB:
            strtab = entry->d_val;
            break;
        case DL_DT_STRSZ:
            object->strsz = entry->d_val;
            break;
        case DL_DT_SYMTAB:
            symtab = entry->d_val;
            break;
        case DL_DT_SYMENT:
            object->syment = entry->d_val;
            break;
        case DL_DT_HASH:
            hash = entry->d_val;
            break;
        case DL_DT_RELA:
            rela = entry->d_val;
            break;
        case DL_DT_RELASZ:
            object->relasz = entry->d_val;
            break;
        case DL_DT_RELAENT:
            object->relaent = entry->d_val;
            break;
        case DL_DT_JMPREL:
            jmprel = entry->d_val;
            break;
        case DL_DT_PLTRELSZ:
            object->pltrelsz = entry->d_val;
            break;
        case DL_DT_PLTREL:
            object->pltrel = entry->d_val;
            break;
        case DL_DT_PLTGOT:
            pltgot = entry->d_val;
            break;
        case DL_DT_FLAGS:
            object->flags = (uint32_t)entry->d_val;
            break;
        case DL_DT_FLAGS_1:
            object->flags1 = (uint32_t)entry->d_val;
            break;
        default:
            break;
        }
    }

    if (object->strsz == 0 || strtab == 0) {
        return -2;
    }
    if (object->syment == 0) {
        object->syment = sizeof(struct dl_sym64);
    }
    if (object->syment < sizeof(struct dl_sym64)) {
        return -3;
    }
    if (object->rela != 0 && object->relaent == 0) {
        object->relaent = sizeof(struct dl_rela64);
    }
    if (object->relaent != 0 &&
        object->relaent < sizeof(struct dl_rela64)) {
        return -4;
    }
    if (symtab == 0 || hash == 0) {
        return -5;
    }
    if (object->pltrel != 0 && object->pltrel != DL_DT_RELA_VALUE) {
        return -6;
    }

    object->strtab = object->bias + strtab;
    object->symtab = object->bias + symtab;
    object->hash = object->bias + hash;
    object->rela = rela != 0 ? object->bias + rela : 0;
    object->jmprel = jmprel != 0 ? object->bias + jmprel : 0;
    object->pltgot = pltgot != 0 ? object->bias + pltgot : 0;

    if (!dl_buffer_in_object(object, object->strtab, object->strsz)) {
        return -7;
    }
    if (!dl_buffer_in_object(object, object->hash, 8)) {
        return -8;
    }

    object->nchain = ((const uint32_t *)(uintptr_t)object->hash)[1];
    if (object->nchain < 2 || object->nchain > 65536) {
        return -9;
    }
    if (!dl_buffer_in_object(object, object->symtab,
                             object->nchain * object->syment)) {
        return -10;
    }
    if (object->rela != 0 &&
        !dl_buffer_in_object(object, object->rela, object->relasz)) {
        return -11;
    }
    if (object->jmprel != 0 &&
        !dl_buffer_in_object(object, object->jmprel, object->pltrelsz)) {
        return -12;
    }
    if (object->pltgot != 0 &&
        !dl_buffer_in_object(object, object->pltgot, 24)) {
        return -13;
    }

    for (uint64_t index = 0; index < count; ++index) {
        const struct dl_dyn *entry = &entries[index];
        const char *text;

        if (entry->d_tag == DL_DT_NULL) {
            break;
        }
        if (entry->d_tag != DL_DT_SONAME && entry->d_tag != DL_DT_NEEDED) {
            continue;
        }
        if (entry->d_val >= object->strsz) {
            return -14;
        }
        text = (const char *)(uintptr_t)(object->strtab + entry->d_val);
        {
            uint64_t remaining = object->strsz - entry->d_val;
            uint32_t limit = remaining < DL_NAME_MAX ? (uint32_t)remaining
                                                     : DL_NAME_MAX;

            if (entry->d_tag == DL_DT_SONAME) {
                dl_copy_string(object->soname, text, limit);
            } else {
                if (object->needed_count >= DL_MAX_NEEDED) {
                    return -15;
                }
                dl_copy_string(object->needed[object->needed_count], text,
                               limit);
                object->needed_count++;
            }
        }
    }

    if (object->soname[0] == '\0') {
        dl_derive_name(object->path, object->soname, DL_NAME_MAX);
    }

    return 0;
}

static int dl_load_object(struct dl_context *ctx, const char *path,
                          uint64_t bias, int is_main, int *out_index)
{
    struct dl_object *object;
    const struct dl_ehdr *header;
    const struct dl_phdr *dynamic = 0;
    uint64_t minimum = ~0ULL;
    uint64_t maximum = 0;
    uint32_t images = 0;
    int index;
    uint32_t length = 0;

    if (ctx == 0 || path == 0) {
        return -1;
    }
    if (ctx->object_count >= DL_MAX_OBJECTS) {
        return -2;
    }

    index = ctx->object_count;
    object = &ctx->objects[index];
    memset(object, 0, sizeof(*object));
    object->context = ctx;
    object->image = ctx->image_pool[index];
    object->bias = bias;
    object->is_main = is_main;
    dl_copy_string(object->path, path, DL_PATH_MAX);

    if (vfs_read_file(ul_vfs(), path, object->image, DL_IMAGE_CAPACITY,
                      &length) != 0) {
        return -3;
    }
    object->image_length = length;

    if (length < sizeof(struct dl_ehdr)) {
        return -4;
    }
    header = (const struct dl_ehdr *)object->image;
    if (header->e_ident[0] != 0x7Fu || header->e_ident[1] != 'E' ||
        header->e_ident[2] != 'L' || header->e_ident[3] != 'F') {
        return -5;
    }
    if (header->e_ident[4] != 2 || header->e_ident[5] != 1 ||
        header->e_ident[6] != 1) {
        return -6;
    }
    if (header->e_type != DL_ET_DYN && header->e_type != DL_ET_EXEC) {
        return -7;
    }
    if (header->e_machine != DL_EM_X86_64 || header->e_version != 1) {
        return -8;
    }
    if (header->e_phentsize != sizeof(struct dl_phdr) ||
        header->e_phnum == 0 || header->e_phnum > 32) {
        return -9;
    }
    if (!dl_range_ok(header->e_phoff,
                     (uint64_t)header->e_phnum * sizeof(struct dl_phdr),
                     length)) {
        return -10;
    }

    for (uint16_t ph = 0; ph < header->e_phnum; ++ph) {
        const struct dl_phdr *program =
            (const struct dl_phdr *)(object->image + header->e_phoff +
                                     (uint64_t)ph * sizeof(struct dl_phdr));

        if (program->p_type == DL_PT_DYNAMIC) {
            dynamic = program;
            continue;
        }
        if (program->p_type != DL_PT_LOAD || program->p_memsz == 0) {
            continue;
        }
        if (program->p_filesz > program->p_memsz) {
            return -11;
        }
        if (!dl_range_ok(program->p_offset, program->p_filesz, length)) {
            return -12;
        }
        if (program->p_vaddr > ~0ULL - program->p_memsz) {
            return -13;
        }
        if (dl_align_down(program->p_vaddr) < minimum) {
            minimum = dl_align_down(program->p_vaddr);
        }
        if (dl_align_up(program->p_vaddr + program->p_memsz) > maximum) {
            maximum = dl_align_up(program->p_vaddr + program->p_memsz);
        }
        images++;
    }

    if (images == 0 || dynamic == 0 || maximum <= minimum) {
        return -14;
    }
    if ((maximum - minimum) / VMM_PAGE_SIZE > DL_MAX_PAGES) {
        return -15;
    }
    if (!dl_range_ok(dynamic->p_offset, dynamic->p_memsz, length)) {
        return -16;
    }
    if (bias > ~0ULL - maximum) {
        return -17;
    }

    object->load_start = bias + minimum;
    object->load_end = bias + maximum;

    for (uint64_t offset = minimum; offset < maximum;
         offset += VMM_PAGE_SIZE) {
        uint64_t physical = pmm_alloc_frame();
        uint64_t virtual_address = bias + offset;

        if (physical == 0) {
            dl_teardown_object(object);
            return -18;
        }
        memset((void *)(uintptr_t)physical, 0, VMM_PAGE_SIZE);
        if (vmm_map_page(virtual_address, physical,
                         VMM_FLAG_WRITABLE | VMM_FLAG_USER) != 0) {
            (void)pmm_free_frame(physical);
            dl_teardown_object(object);
            return -19;
        }
        object->page_addr[object->pages++] = virtual_address;
    }

    for (uint16_t ph = 0; ph < header->e_phnum; ++ph) {
        const struct dl_phdr *program =
            (const struct dl_phdr *)(object->image + header->e_phoff +
                                     (uint64_t)ph * sizeof(struct dl_phdr));

        if (program->p_type != DL_PT_LOAD || program->p_filesz == 0) {
            continue;
        }
        memcpy((void *)(uintptr_t)(bias + program->p_vaddr),
               object->image + program->p_offset, (size_t)program->p_filesz);
    }

    if (dl_collect_dynamic(object, dynamic) != 0) {
        dl_teardown_object(object);
        return -20;
    }

    object->entry = bias + header->e_entry;
    object->used = 1;
    ctx->object_count++;

    if (out_index != 0) {
        *out_index = index;
    }
    return 0;
}

struct dl_object *dl_find_object(struct dl_context *ctx, const char *soname)
{
    if (ctx == 0 || soname == 0) {
        return 0;
    }
    for (int index = 0; index < ctx->object_count; ++index) {
        struct dl_object *object = &ctx->objects[index];

        if (object->used != 0 && ul_streq(object->soname, soname) != 0) {
            return object;
        }
    }
    return 0;
}

int dl_context_init(struct dl_context *ctx)
{
    if (ctx == 0) {
        return -1;
    }
    memset(ctx, 0, sizeof(*ctx));
    ctx->main_index = -1;
    return 0;
}

int dl_load_main(struct dl_context *ctx, const char *path)
{
    char dependency_path[DL_PATH_MAX];
    int index = -1;
    int result;

    result = dl_load_object(ctx, path, DL_MAIN_BASE, 1, &index);
    if (result != 0) {
        return result;
    }
    ctx->main_index = index;

    for (int cursor = 0; cursor < ctx->object_count; ++cursor) {
        struct dl_object *object = &ctx->objects[cursor];

        for (uint32_t needed = 0; needed < object->needed_count; ++needed) {
            const char *name = object->needed[needed];
            struct dl_object *existing = dl_find_object(ctx, name);
            uint64_t bias;
            int dependency_index = -1;

            if (existing != 0) {
                continue;
            }
            if (name[0] == '/') {
                dl_copy_string(dependency_path, name, DL_PATH_MAX);
            } else {
                ul_strcpy(dependency_path, "/initrd/lib/");
                ul_strcat(dependency_path, name);
            }
            bias = DL_LIB_BASE +
                   (uint64_t)ctx->object_count * DL_LIB_STRIDE;
            result = dl_load_object(ctx, dependency_path, bias, 0,
                                    &dependency_index);
            if (result != 0) {
                return -100 + result;
            }
        }
    }

    return 0;
}

static int dl_symbol_name(const struct dl_object *object, uint32_t index,
                          const char **out_name, const struct dl_sym64 **out_sym)
{
    const struct dl_sym64 *symbol;

    if (object == 0 || out_name == 0) {
        return -1;
    }
    if (index == 0 || index >= object->nchain) {
        return -1;
    }
    symbol = (const struct dl_sym64 *)(uintptr_t)(object->symtab +
                                                  (uint64_t)index *
                                                      object->syment);
    if (symbol->st_name == 0 || symbol->st_name >= object->strsz) {
        return -1;
    }
    *out_name = (const char *)(uintptr_t)(object->strtab + symbol->st_name);
    {
        uint64_t available = object->strsz - symbol->st_name;
        uint64_t length = 0;

        while (length < available && (*out_name)[length] != '\0') {
            ++length;
        }
        if (length == available) {
            return -1;
        }
    }
    if (out_sym != 0) {
        *out_sym = symbol;
    }
    return 0;
}

static int dl_lookup_in_object(const struct dl_object *object, const char *name,
                               uint64_t *addr_out, uint64_t *size_out)
{
    for (uint64_t index = 1; index < object->nchain; ++index) {
        const struct dl_sym64 *symbol;
        const char *symbol_name;
        uint8_t binding;

        if (dl_symbol_name(object, (uint32_t)index, &symbol_name,
                           &symbol) != 0) {
            continue;
        }
        if (symbol->st_shndx == DL_SHN_UNDEF) {
            continue;
        }
        binding = (uint8_t)(symbol->st_info >> 4);
        if (binding == DL_STB_LOCAL) {
            continue;
        }
        if (binding != DL_STB_GLOBAL && binding != DL_STB_WEAK) {
            continue;
        }
        if (ul_streq(symbol_name, name) == 0) {
            continue;
        }
        if (addr_out != 0) {
            *addr_out = object->bias + symbol->st_value;
        }
        if (size_out != 0) {
            *size_out = symbol->st_size;
        }
        return 0;
    }
    return -1;
}

int dl_lookup(struct dl_context *ctx, const char *name, uint64_t *addr_out,
              uint64_t *size_out)
{
    if (ctx == 0 || name == 0) {
        return -1;
    }
    for (uint32_t index = 0; index < ctx->copies; ++index) {
        if (ctx->copy_table[index].used != 0 &&
            ul_streq(ctx->copy_table[index].name, name) != 0) {
            if (addr_out != 0) {
                *addr_out = ctx->copy_table[index].addr;
            }
            if (size_out != 0) {
                *size_out = ctx->copy_table[index].size;
            }
            return 0;
        }
    }
    for (int index = 0; index < ctx->object_count; ++index) {
        struct dl_object *object = &ctx->objects[index];

        if (object->used == 0) {
            continue;
        }
        if (dl_lookup_in_object(object, name, addr_out, size_out) == 0) {
            return 0;
        }
    }
    return -1;
}

static int dl_copy_add(struct dl_context *ctx, const char *name, uint64_t addr,
                       uint64_t size)
{
    for (uint32_t index = 0; index < ctx->copies; ++index) {
        if (ctx->copy_table[index].used != 0 &&
            ul_streq(ctx->copy_table[index].name, name) != 0) {
            ctx->copy_table[index].addr = addr;
            ctx->copy_table[index].size = size;
            return 0;
        }
    }
    if (ctx->copies >= (uint32_t)(DL_MAX_OBJECTS * 4u)) {
        return -1;
    }
    ctx->copy_table[ctx->copies].used = 1;
    dl_copy_string(ctx->copy_table[ctx->copies].name, name, DL_NAME_MAX);
    ctx->copy_table[ctx->copies].addr = addr;
    ctx->copy_table[ctx->copies].size = size;
    ctx->copies++;
    return 0;
}

static int dl_lookup_skip(struct dl_context *ctx, const char *name,
                          const struct dl_object *skip, uint64_t *addr_out,
                          uint64_t *size_out)
{
    for (int index = 0; index < ctx->object_count; ++index) {
        struct dl_object *object = &ctx->objects[index];

        if (object->used == 0 || object == skip) {
            continue;
        }
        if (dl_lookup_in_object(object, name, addr_out, size_out) == 0) {
            return 0;
        }
    }
    return -1;
}

static int dl_apply_rela(struct dl_context *ctx, struct dl_object *object,
                         const struct dl_rela64 *rela, int allow_lazy,
                         uint32_t *deferred)
{
    uint32_t type = DL_ELF64_R_TYPE(rela->r_info);
    uint32_t symbol_index = DL_ELF64_R_SYM(rela->r_info);
    uint64_t address = object->bias + rela->r_offset;

    if (type == DL_R_NONE) {
        return 0;
    }
    if (type == DL_R_RELATIVE) {
        if (!dl_buffer_in_object(object, address, 8)) {
            return -8;
        }
        *(uint64_t *)(uintptr_t)address =
            object->bias + (uint64_t)rela->r_addend;
        return 0;
    }
    if (type == DL_R_IRELATIVE) {
        uint64_t (*resolver)(void);

        if (!dl_buffer_in_object(object, address, 8)) {
            return -8;
        }
        resolver = (uint64_t (*)(void))(uintptr_t)(object->bias +
                                                   (uint64_t)rela->r_addend);
        *(uint64_t *)(uintptr_t)address = resolver();
        return 0;
    }
    if (allow_lazy != 0 && type == DL_R_JUMP_SLOT) {
        if (!dl_buffer_in_object(object, address, 8)) {
            return -8;
        }
        *(uint64_t *)(uintptr_t)address += object->bias;
        if (deferred != 0) {
            *deferred = *deferred + 1u;
        }
        return 0;
    }

    {
        const char *name = 0;
        const struct dl_sym64 *symbol = 0;
        uint64_t resolved = 0;
        uint64_t resolved_size = 0;
        uint8_t binding = DL_STB_GLOBAL;

        if (dl_symbol_name(object, symbol_index, &name, &symbol) != 0) {
            return -1;
        }
        binding = (uint8_t)(symbol->st_info >> 4);
        if (type == DL_R_COPY) {
            if (dl_lookup_skip(ctx, name, object, &resolved,
                               &resolved_size) != 0) {
                return -7;
            }
        } else if (dl_lookup(ctx, name, &resolved, &resolved_size) != 0) {
            if (binding == DL_STB_WEAK) {
                resolved = 0;
            } else {
                return -2;
            }
        }

        switch (type) {
        case DL_R_64:
            if (!dl_buffer_in_object(object, address, 8)) {
                return -8;
            }
            *(uint64_t *)(uintptr_t)address =
                resolved + (uint64_t)rela->r_addend;
            return 0;
        case DL_R_GLOB_DAT:
            if (!dl_buffer_in_object(object, address, 8)) {
                return -8;
            }
            *(uint64_t *)(uintptr_t)address =
                resolved + (uint64_t)rela->r_addend;
            return 0;
        case DL_R_JUMP_SLOT:
            if (!dl_buffer_in_object(object, address, 8)) {
                return -8;
            }
            *(uint64_t *)(uintptr_t)address =
                resolved + (uint64_t)rela->r_addend;
            return 0;
        case DL_R_COPY:
            if (resolved == 0 || resolved == address) {
                return -3;
            }
            if (resolved_size == 0 ||
                !dl_buffer_in_object(object, address, resolved_size)) {
                return -4;
            }
            memcpy((void *)(uintptr_t)address, (const void *)(uintptr_t)resolved,
                   (size_t)resolved_size);
            if (dl_copy_add(ctx, name, address, resolved_size) != 0) {
                return -5;
            }
            return 0;
        case DL_R_PC32:
            if (!dl_buffer_in_object(object, address, 4)) {
                return -8;
            }
            *(uint32_t *)(uintptr_t)address =
                (uint32_t)(resolved + (uint64_t)rela->r_addend - address);
            return 0;
        case DL_R_32:
            if (!dl_buffer_in_object(object, address, 4)) {
                return -8;
            }
            *(uint32_t *)(uintptr_t)address =
                (uint32_t)(resolved + (uint64_t)rela->r_addend);
            return 0;
        case DL_R_32S:
            if (!dl_buffer_in_object(object, address, 4)) {
                return -8;
            }
            *(int32_t *)(uintptr_t)address =
                (int32_t)(resolved + (uint64_t)rela->r_addend);
            return 0;
        default:
            return -6;
        }
    }
}

static int dl_apply_rela_table(struct dl_context *ctx, struct dl_object *object,
                               uint64_t table, uint64_t size, uint64_t entry_size,
                               int allow_lazy, uint32_t *deferred)
{
    uint64_t count;

    if (table == 0 || size == 0) {
        return 0;
    }
    if (entry_size < sizeof(struct dl_rela64) || (size % entry_size) != 0) {
        return -1;
    }
    count = size / entry_size;
    for (uint64_t index = 0; index < count; ++index) {
        const struct dl_rela64 *rela =
            (const struct dl_rela64 *)(uintptr_t)(table + index * entry_size);

        if (dl_apply_rela(ctx, object, rela, allow_lazy, deferred) != 0) {
            return -2;
        }
    }
    return 0;
}

int dl_relocate_all(struct dl_context *ctx)
{
    if (ctx == 0) {
        return -1;
    }
    for (int index = 0; index < ctx->object_count; ++index) {
        struct dl_object *object = &ctx->objects[index];

        if (object->used == 0 || object->rela == 0) {
            continue;
        }
        if (dl_apply_rela_table(ctx, object, object->rela, object->relasz,
                                object->relaent, 0, 0) != 0) {
            return -2;
        }
    }

    for (int index = 0; index < ctx->object_count; ++index) {
        struct dl_object *object = &ctx->objects[index];
        int bind_now;

        if (object->used == 0 || object->jmprel == 0 ||
            object->pltrelsz == 0) {
            continue;
        }
        bind_now = (object->flags & DL_DF_BIND_NOW) != 0 ||
                   (object->flags1 & DL_DF_1_NOW) != 0;
        if (bind_now != 0) {
            if (dl_apply_rela_table(ctx, object, object->jmprel,
                                    object->pltrelsz, sizeof(struct dl_rela64),
                                    0, 0) != 0) {
                return -3;
            }
        } else {
            uint64_t *got;
            uint32_t deferred = 0;

            if (object->pltgot == 0) {
                return -4;
            }
            if (dl_apply_rela_table(ctx, object, object->jmprel,
                                    object->pltrelsz,
                                    sizeof(struct dl_rela64), 1,
                                    &deferred) != 0) {
                return -5;
            }
            got = (uint64_t *)(uintptr_t)object->pltgot;
            got[1] = (uint64_t)(uintptr_t)object;
            got[2] = (uint64_t)(uintptr_t)&dl_resolve_trampoline;
            object->lazy_plt = 1;
        }
    }
    return 0;
}

uint64_t dl_bind_lazy(struct dl_object *object, uint64_t reloc_index)
{
    struct dl_context *ctx;
    const struct dl_rela64 *rela;
    const char *name = 0;
    const struct dl_sym64 *symbol = 0;
    uint64_t count;
    uint64_t address = 0;
    uint64_t size = 0;

    if (object == 0 || object->context == 0) {
        return 0;
    }
    ctx = object->context;
    if (object->pltrel != DL_DT_RELA_VALUE || object->jmprel == 0 ||
        object->pltrelsz < sizeof(struct dl_rela64)) {
        return 0;
    }
    count = object->pltrelsz / sizeof(struct dl_rela64);
    if (reloc_index >= count) {
        return 0;
    }
    rela = (const struct dl_rela64 *)(uintptr_t)(object->jmprel +
                                                 reloc_index *
                                                     sizeof(struct dl_rela64));
    if (DL_ELF64_R_TYPE(rela->r_info) != DL_R_JUMP_SLOT) {
        return 0;
    }
    if (dl_symbol_name(object, DL_ELF64_R_SYM(rela->r_info), &name,
                       &symbol) != 0) {
        return 0;
    }
    if (dl_lookup(ctx, name, &address, &size) != 0) {
        return 0;
    }
    *(uint64_t *)(uintptr_t)(object->bias + rela->r_offset) = address;
    ctx->resolver_calls++;
    return address;
}

int dl_destroy(struct dl_context *ctx)
{
    if (ctx == 0) {
        return -1;
    }
    for (int index = 0; index < ctx->object_count; ++index) {
        if (ctx->objects[index].used != 0) {
            dl_teardown_object(&ctx->objects[index]);
        }
    }
    memset(ctx, 0, sizeof(*ctx));
    ctx->main_index = -1;
    return 0;
}
