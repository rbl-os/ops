#include "devfs.h"

#include "entropy.h"
#include "serial.h"

enum devfs_kind {
    DEVFS_UART = 1,
    DEVFS_NULL = 2,
    DEVFS_RANDOM = 3
};

struct devfs_device {
    enum devfs_kind kind;
    const char *name;
};

static const struct devfs_device devfs_uart = { DEVFS_UART, "uart" };
static const struct devfs_device devfs_null = { DEVFS_NULL, "null" };
static const struct devfs_device devfs_random = { DEVFS_RANDOM, "random" };
static const struct devfs_device devfs_urandom = { DEVFS_RANDOM, "urandom" };

static int devfs_read(struct vfs_node *node, uint64_t offset, void *buffer,
                      uint32_t length, uint32_t *out_length)
{
    const struct devfs_device *device;
    char *bytes = (char *)buffer;
    uint32_t read = 0;

    (void)offset;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    if (length > 0 && buffer == 0) {
        return -1;
    }

    device = (const struct devfs_device *)node->private;
    if (device != 0 && device->kind == DEVFS_UART) {
        while (read < length) {
            int value = serial_try_getc();

            if (value < 0) {
                break;
            }
            bytes[read++] = (char)value;
        }
    } else if (device != 0 && device->kind == DEVFS_RANDOM) {
        int random_length = entropy_getrandom(bytes, length);

        if (random_length < 0 || (uint32_t)random_length != length) {
            return -1;
        }
        read = (uint32_t)random_length;
    }

    *out_length = read;
    return 0;
}

static int devfs_write(struct vfs_node *node, uint64_t offset,
                       const void *buffer, uint32_t length,
                       uint32_t *out_length)
{
    const struct devfs_device *device;
    const char *bytes = (const char *)buffer;

    (void)offset;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    if (length > 0 && buffer == 0) {
        return -1;
    }

    device = (const struct devfs_device *)node->private;
    if (device != 0 && device->kind == DEVFS_UART) {
        for (uint32_t index = 0; index < length; ++index) {
            serial_putc(bytes[index]);
        }
    } else if (device != 0 && device->kind == DEVFS_RANDOM) {
        if (entropy_add_entropy_untrusted(bytes, length) != 0) {
            return -1;
        }
    }

    *out_length = length;
    return 0;
}

static int devfs_truncate(struct vfs_node *node, uint64_t size)
{
    (void)node;
    (void)size;
    return -1;
}

static int devfs_remove(struct vfs_node *node)
{
    (void)node;
    return -1;
}

static const struct vfs_ops devfs_file_ops = {
    devfs_read,
    devfs_write,
    devfs_truncate,
    devfs_remove,
    0,
    0,
    0,
    0,
    0
};

const struct vfs_ops *devfs_ops(void)
{
    return &devfs_file_ops;
}

static struct vfs_node *make_device(const char *name,
                                    const struct devfs_device *device)
{
    struct vfs_node *node = vfs_node_create(name, VFS_NODE_DEV, 0666u);

    if (node == 0) {
        return 0;
    }

    node->ops = &devfs_file_ops;
    node->private = (void *)(uintptr_t)device;

    return node;
}

struct vfs_node *devfs_create(void)
{
    struct vfs_node *root = vfs_node_create_root("/", VFS_NODE_DIR, 0755u);
    struct vfs_node *uart;
    struct vfs_node *null_device;
    struct vfs_node *random_device;
    struct vfs_node *urandom_device;

    if (root == 0) {
        return 0;
    }
    root->ops = &devfs_file_ops;

    uart = make_device("uart", &devfs_uart);
    null_device = make_device("null", &devfs_null);
    random_device = make_device("random", &devfs_random);
    urandom_device = make_device("urandom", &devfs_urandom);

    if (uart == 0 || null_device == 0 || random_device == 0 ||
        urandom_device == 0 ||
        vfs_node_add_child(root, uart) != 0 ||
        vfs_node_add_child(root, null_device) != 0 ||
        vfs_node_add_child(root, random_device) != 0 ||
        vfs_node_add_child(root, urandom_device) != 0) {
        return 0;
    }

    return root;
}
