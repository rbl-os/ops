#ifndef RBOS_FS_SIMPLEFS_H
#define RBOS_FS_SIMPLEFS_H

#include "vfs.h"

#define SIMPLEFS_BLOCK_SIZE 512u
#define SIMPLEFS_MAX_INODES 16u
#define SIMPLEFS_NAME_MAX 32u
#define SIMPLEFS_MAGIC "RBOSFS01"
#define SIMPLEFS_VERSION 1u

struct simplefs_superblock {
    char magic[8];
    uint32_t version;
    uint32_t block_size;
    uint32_t total_blocks;
    uint32_t inode_count;
    uint32_t inode_table_lba;
    uint32_t inode_table_blocks;
    uint32_t bitmap_lba;
    uint32_t bitmap_blocks;
    uint32_t data_lba;
    uint32_t root_inode;
    uint32_t used_inodes;
    uint32_t generation;
    uint32_t checksum;
} __attribute__((packed));

struct simplefs_inode {
    uint32_t used;
    uint32_t type;
    uint32_t mode;
    uint32_t parent;
    uint64_t size;
    uint32_t first_block;
    uint32_t block_count;
    char name[SIMPLEFS_NAME_MAX];
} __attribute__((packed));

const struct vfs_ops *simplefs_ops(void);
int simplefs_mount(struct vfs *vfs, const char *mountpoint, int *out_fresh);
int simplefs_ready(void);

#endif
