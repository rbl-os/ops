#ifndef RBOS_FS_DEVFS_H
#define RBOS_FS_DEVFS_H

#include "vfs.h"

const struct vfs_ops *devfs_ops(void);
struct vfs_node *devfs_create(void);

#endif
