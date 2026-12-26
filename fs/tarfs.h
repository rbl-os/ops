#ifndef RBOS_FS_TARFS_H
#define RBOS_FS_TARFS_H

#include "vfs.h"

const struct vfs_ops *tarfs_ops(void);
struct vfs_node *tarfs_create(const uint8_t *blob, uint32_t length);
int tarfs_verify(const uint8_t *blob, uint32_t length, uint32_t *out_files);

#endif
