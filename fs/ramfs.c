#include "vfs_internal.h"
#include "ramfs.h"

static const struct vfs_ops ramfs_file_ops = {
    vfs_node_read_data,
    vfs_node_write_data_raw,
    vfs_node_truncate_data_raw,
    0,
    0,
    0,
    0,
    0,
    0
};

const struct vfs_ops *ramfs_ops(void)
{
    return &ramfs_file_ops;
}

struct vfs_node *ramfs_create_root(void)
{
    struct vfs_node *root = vfs_node_create("/", VFS_NODE_DIR, 0755u);

    if (root != 0) {
        root->ops = &ramfs_file_ops;
    }

    return root;
}
