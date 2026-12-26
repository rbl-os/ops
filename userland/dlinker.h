#ifndef RBOS_USERLAND_DLINKER_H
#define RBOS_USERLAND_DLINKER_H

#include <stdint.h>

#define DL_MAX_OBJECTS 8
#define DL_MAX_NEEDED 8
#define DL_MAX_PAGES 64
#define DL_IMAGE_CAPACITY 65536u
#define DL_PATH_MAX 128
#define DL_NAME_MAX 64

#define DL_MAIN_BASE 0x0000009000000000ULL
#define DL_LIB_BASE 0x0000009001000000ULL
#define DL_LIB_STRIDE 0x0000000000100000ULL

#define DL_ELF64_R_SYM(info) ((uint32_t)((info) >> 32))
#define DL_ELF64_R_TYPE(info) ((uint32_t)((info) & 0xffffffffu))

#define DL_R_JUMP_SLOT 7u

struct dl_rela64 {
    uint64_t r_offset;
    uint64_t r_info;
    int64_t r_addend;
} __attribute__((packed));

struct dl_sym64 {
    uint32_t st_name;
    uint8_t st_info;
    uint8_t st_other;
    uint16_t st_shndx;
    uint64_t st_value;
    uint64_t st_size;
} __attribute__((packed));

struct dl_object {
    int used;
    int is_main;
    int lazy_plt;
    char path[DL_PATH_MAX];
    char soname[DL_NAME_MAX];
    uint8_t *image;
    uint32_t image_length;
    uint64_t bias;
    uint64_t entry;
    uint64_t load_start;
    uint64_t load_end;
    uint64_t dynamic_addr;
    uint64_t symtab;
    uint64_t strtab;
    uint64_t strsz;
    uint64_t syment;
    uint64_t hash;
    uint64_t nchain;
    uint64_t rela;
    uint64_t relasz;
    uint64_t relaent;
    uint64_t jmprel;
    uint64_t pltrelsz;
    uint64_t pltrel;
    uint64_t pltgot;
    uint32_t flags;
    uint32_t flags1;
    uint32_t needed_count;
    char needed[DL_MAX_NEEDED][DL_NAME_MAX];
    uint32_t pages;
    uint64_t page_addr[DL_MAX_PAGES];
    struct dl_context *context;
};

struct dl_copy {
    int used;
    char name[DL_NAME_MAX];
    uint64_t addr;
    uint64_t size;
};

struct dl_context {
    struct dl_object objects[DL_MAX_OBJECTS];
    int object_count;
    int main_index;
    uint32_t resolver_calls;
    uint32_t copies;
    struct dl_copy copy_table[DL_MAX_OBJECTS * 4u];
    uint8_t image_pool[DL_MAX_OBJECTS][DL_IMAGE_CAPACITY];
};

int dl_context_init(struct dl_context *ctx);
int dl_load_main(struct dl_context *ctx, const char *path);
int dl_relocate_all(struct dl_context *ctx);
int dl_lookup(struct dl_context *ctx, const char *name, uint64_t *addr_out,
              uint64_t *size_out);
struct dl_object *dl_find_object(struct dl_context *ctx, const char *soname);
int dl_destroy(struct dl_context *ctx);

uint64_t dl_bind_lazy(struct dl_object *object, uint64_t reloc_index);
extern uint64_t dl_resolve_trampoline(void);

#endif
