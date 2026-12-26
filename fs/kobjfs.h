#ifndef RBOS_FS_KOBJFS_H
#define RBOS_FS_KOBJFS_H

#include <stdint.h>

#include "vfs.h"

#define KOBJFS_SCRATCH_BYTES 4096u

struct kobjfs_buf {
    char *data;
    uint32_t capacity;
    uint32_t length;
    int overflow;
};

typedef int (*kobjfs_render_fn)(void *arg, struct kobjfs_buf *out);

struct kobjfs_file {
    kobjfs_render_fn render;
    void *arg;
};

void kobjfs_buf_init(struct kobjfs_buf *buf, char *data, uint32_t capacity);
void kobjfs_buf_putc(struct kobjfs_buf *buf, char value);
void kobjfs_buf_puts(struct kobjfs_buf *buf, const char *text);
void kobjfs_buf_dec(struct kobjfs_buf *buf, uint64_t value);
void kobjfs_buf_hex(struct kobjfs_buf *buf, uint64_t value);

const struct vfs_ops *kobjfs_file_ops(void);
struct vfs_node *kobjfs_create_root(void);
struct vfs_node *kobjfs_add_dir(struct vfs_node *parent, const char *name);
struct vfs_node *kobjfs_add_file(struct vfs_node *parent, const char *name,
                                 kobjfs_render_fn render, void *arg);

#endif
