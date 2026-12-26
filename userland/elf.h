#ifndef RBOS_USERLAND_ELF_H
#define RBOS_USERLAND_ELF_H

#include <stdint.h>

#define ELF64_MAX_LOAD_SEGMENTS 16
#define ELF64_MAX_IMAGE_PAGES 1024
#define ELF64_MAX_STACK_PAGES 32
#define ELF64_MAX_ARGS 32
#define ELF64_MAX_ENVS 32
#define ELF64_EXEC_IMAGE_CAPACITY 65536u
#define ELF64_EXIT_VECTOR 0x81

/*
 * Images must be linked at or above the 4 GiB identity-map boundary.  The
 * kernel VMM only installs 4 KiB user mappings above that boundary; lower
 * virtual addresses are covered by read/write huge pages owned by the
 * kernel and cannot be used for a process image.
 */
#define ELF64_MIN_IMAGE_BASE 0x0000000100000000ULL
#define ELF64_MIN_STACK_HEADROOM_PAGES 2u

struct elf64_segment {
    uint64_t offset;
    uint64_t vaddr;
    uint64_t filesz;
    uint64_t memsz;
    uint64_t align;
    uint32_t flags;
};

struct elf64_image {
    uint64_t entry;
    uint64_t base;
    uint64_t end;
    uint64_t size;
    uint16_t type;
    uint16_t machine;
    uint16_t segments;
    struct elf64_segment loads[ELF64_MAX_LOAD_SEGMENTS];
};

struct elf64_stack {
    uint64_t base;
    uint64_t top;
    uint64_t initial_rsp;
    uint32_t pages;
    uint32_t argc;
    uint32_t envc;
};

struct elf64_process {
    uint64_t entry;
    uint64_t base;
    uint64_t size;
    uint32_t pages;
    struct elf64_stack stack;
};

struct vfs;

int elf64_parse(const void *image, uint32_t length, struct elf64_image *out);
int elf64_load_process(const void *image, uint32_t length,
                       const struct elf64_image *parsed,
                       struct elf64_process *out);
int elf64_build_stack(struct elf64_process *process,
                      const char *const argv[],
                      const char *const envp[]);
int elf64_execve(struct vfs *vfs, const char *path,
                 const char *const argv[], const char *const envp[],
                 struct elf64_process *out);
int elf64_execve_with_buffer(struct vfs *vfs, const char *path,
                             const char *const argv[],
                             const char *const envp[],
                             struct elf64_process *out, void *image_buffer,
                             uint32_t capacity);
int elf64_enter(uint64_t entry, uint64_t initial_rsp);
int elf64_unload_process(struct elf64_process *process);

#endif
