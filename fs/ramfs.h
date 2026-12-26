#ifndef RBOS_FS_RAMFS_H
#define RBOS_FS_RAMFS_H

#include "vfs.h"

const struct vfs_ops *ramfs_ops(void);
struct vfs_node *ramfs_create_root(void);

#endif
