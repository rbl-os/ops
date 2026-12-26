#ifndef RBOS_FS_PROCFS_H
#define RBOS_FS_PROCFS_H

#include "vfs.h"

const struct vfs_ops *procfs_ops(void);
struct vfs_node *procfs_create(void);

#endif
