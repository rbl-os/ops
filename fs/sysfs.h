#ifndef RBOS_FS_SYSFS_H
#define RBOS_FS_SYSFS_H

#include <stdint.h>

#include "vfs.h"

const struct vfs_ops *sysfs_ops(void);
struct vfs_node *sysfs_create(void);
uint32_t sysfs_pci_device_count(void);

#endif
