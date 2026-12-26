#ifndef RBOS_FS_VFS_INTERNAL_H
#define RBOS_FS_VFS_INTERNAL_H

#include "vfs.h"

int vfs_name_valid(const char *name);

/*
 * Unaccounted backing-store helpers used only by filesystem implementations
 * and VFS transactional rollback.  Filesystems that own quota/accounting
 * (such as tmpfs) must route public VFS mutations through their vfs_ops.
 */
int vfs_node_set_data_unchecked(struct vfs_node *node, const void *data,
                                uint32_t length);
int vfs_node_read_data_unchecked(struct vfs_node *node, uint64_t offset,
                                 void *buffer, uint32_t length,
                                 uint32_t *out_length);
int vfs_node_write_data_unchecked(struct vfs_node *node, uint64_t offset,
                                  const void *buffer, uint32_t length,
                                  uint32_t *out_length);
int vfs_node_truncate_data_unchecked(struct vfs_node *node, uint64_t size);
int vfs_node_set_data_raw(struct vfs_node *node, const void *data,
                          uint32_t length);
int vfs_node_write_data_raw(struct vfs_node *node, uint64_t offset,
                            const void *buffer, uint32_t length,
                            uint32_t *out_length);
int vfs_node_truncate_data_raw(struct vfs_node *node, uint64_t size);

#endif
