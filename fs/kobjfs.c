#include "kobjfs.h"

#include "heap.h"
#include "memutil.h"

void kobjfs_buf_init(struct kobjfs_buf *buf, char *data, uint32_t capacity)
{
    if (buf == 0) {
        return;
    }

    buf->data = data;
    buf->capacity = capacity;
    buf->length = 0;
    buf->overflow = 0;
}

void kobjfs_buf_putc(struct kobjfs_buf *buf, char value)
{
    if (buf == 0 || buf->data == 0) {
        return;
    }
    if (buf->length >= buf->capacity) {
        buf->overflow = 1;
        return;
    }

    buf->data[buf->length++] = value;
}

void kobjfs_buf_puts(struct kobjfs_buf *buf, const char *text)
{
    if (text == 0) {
        return;
    }

    for (size_t index = 0; text[index] != '\0'; ++index) {
        kobjfs_buf_putc(buf, text[index]);
    }
}

void kobjfs_buf_dec(struct kobjfs_buf *buf, uint64_t value)
{
    char digits[32];
    uint32_t count = 0;

    if (value == 0) {
        kobjfs_buf_putc(buf, '0');
        return;
    }

    while (value > 0 && count < sizeof(digits)) {
        digits[count++] = (char)('0' + (value % 10u));
        value /= 10u;
    }

    while (count > 0) {
        kobjfs_buf_putc(buf, digits[--count]);
    }
}

void kobjfs_buf_hex(struct kobjfs_buf *buf, uint64_t value)
{
    static const char hex_digits[] = "0123456789abcdef";
    int started = 0;

    for (int shift = 60; shift >= 0; shift -= 4) {
        uint32_t nibble = (uint32_t)((value >> shift) & 0xFu);

        if (nibble != 0 || started || shift == 0) {
            kobjfs_buf_putc(buf, hex_digits[nibble]);
            started = 1;
        }
    }
}

static int kobjfs_read(struct vfs_node *node, uint64_t offset, void *buffer,
                       uint32_t length, uint32_t *out_length)
{
    struct kobjfs_file *file;
    char scratch[KOBJFS_SCRATCH_BYTES];
    struct kobjfs_buf out;
    uint32_t available;
    uint32_t copy;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    *out_length = 0;
    if (length > 0 && buffer == 0) {
        return -1;
    }

    file = (struct kobjfs_file *)node->private;
    if (file == 0 || file->render == 0) {
        return -1;
    }

    kobjfs_buf_init(&out, scratch, sizeof(scratch));
    if (file->render(file->arg, &out) != 0 || out.overflow != 0) {
        return -1;
    }

    if (offset >= out.length) {
        return 0;
    }

    available = out.length - (uint32_t)offset;
    copy = length < available ? length : available;
    memcpy(buffer, scratch + offset, copy);
    *out_length = copy;

    return 0;
}

static int kobjfs_write(struct vfs_node *node, uint64_t offset,
                        const void *buffer, uint32_t length,
                        uint32_t *out_length)
{
    (void)node;
    (void)offset;
    (void)buffer;
    (void)length;
    (void)out_length;

    return -1;
}

static int kobjfs_truncate(struct vfs_node *node, uint64_t size)
{
    (void)node;
    (void)size;

    return -1;
}

static int kobjfs_remove(struct vfs_node *node)
{
    (void)node;

    return -1;
}

static const struct vfs_ops kobjfs_ops = {
    kobjfs_read,
    kobjfs_write,
    kobjfs_truncate,
    kobjfs_remove,
    0,
    0,
    0,
    0,
    0
};

const struct vfs_ops *kobjfs_file_ops(void)
{
    return &kobjfs_ops;
}

struct vfs_node *kobjfs_create_root(void)
{
    struct vfs_node *root = vfs_node_create_root("/", VFS_NODE_DIR, 0555u);

    if (root != 0) {
        root->ops = &kobjfs_ops;
    }

    return root;
}

struct vfs_node *kobjfs_add_dir(struct vfs_node *parent, const char *name)
{
    struct vfs_node *node;

    if (parent == 0 || name == 0) {
        return 0;
    }

    node = vfs_node_create(name, VFS_NODE_DIR, 0555u);
    if (node == 0) {
        return 0;
    }
    node->ops = &kobjfs_ops;

    if (vfs_node_add_child(parent, node) != 0) {
        return 0;
    }

    return node;
}

struct vfs_node *kobjfs_add_file(struct vfs_node *parent, const char *name,
                                 kobjfs_render_fn render, void *arg)
{
    struct vfs_node *node;
    struct kobjfs_file *file;

    if (parent == 0 || name == 0 || render == 0) {
        return 0;
    }

    file = (struct kobjfs_file *)kzalloc(sizeof(*file));
    if (file == 0) {
        return 0;
    }
    file->render = render;
    file->arg = arg;

    node = vfs_node_create(name, VFS_NODE_FILE, 0444u);
    if (node == 0) {
        return 0;
    }
    node->ops = &kobjfs_ops;
    node->private = file;

    if (vfs_node_add_child(parent, node) != 0) {
        return 0;
    }

    return node;
}
