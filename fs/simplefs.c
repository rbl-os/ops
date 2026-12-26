#include "simplefs.h"
#include "vfs_internal.h"

#include "heap.h"
#include "memutil.h"
#include "block.h"

#define SIMPLEFS_INODE_TABLE_LBA 1u
#define SIMPLEFS_INODE_TABLE_BLOCKS 2u
#define SIMPLEFS_BITMAP_LBA 3u
#define SIMPLEFS_BITMAP_BLOCKS 1u
#define SIMPLEFS_DATA_LBA 4u
#define SIMPLEFS_MAX_BLOCKS 4096u
#define SIMPLEFS_ROOT_INODE 0u
#define SIMPLEFS_TYPE_FILE 1u
#define SIMPLEFS_TYPE_DIR 2u

struct simplefs_state {
    int ready;
    int fresh;
    struct simplefs_superblock super;
    struct simplefs_inode inodes[SIMPLEFS_MAX_INODES];
    uint8_t bitmap[SIMPLEFS_BLOCK_SIZE];
};

static struct simplefs_state simplefs;

static void block_set(uint32_t data_index, int used);

static uint32_t super_checksum(const struct simplefs_superblock *super)
{
    const uint8_t *bytes = (const uint8_t *)super;
    size_t length = sizeof(*super) - sizeof(super->checksum);
    uint32_t hash = 2166136261u;

    for (size_t index = 0; index < length; ++index) {
        hash ^= bytes[index];
        hash *= 16777619u;
    }

    return hash;
}

static int read_sectors(uint64_t lba, void *buffer, uint32_t count)
{
    return block_read(lba, buffer, count) < 0 ? -1 : 0;
}

static int write_sectors(uint64_t lba, const void *buffer, uint32_t count)
{
    return block_write(lba, buffer, count) < 0 ? -1 : 0;
}

static uint32_t count_used_inodes(void)
{
    uint32_t count = 0;

    for (uint32_t index = 0; index < SIMPLEFS_MAX_INODES; ++index) {
        if (simplefs.inodes[index].used != 0) {
            ++count;
        }
    }

    return count;
}

static int write_inode_table(void)
{
    uint8_t *table = (uint8_t *)kmalloc_aligned(
        SIMPLEFS_INODE_TABLE_BLOCKS * SIMPLEFS_BLOCK_SIZE, SIMPLEFS_BLOCK_SIZE);
    int result;

    if (table == 0) {
        return -1;
    }

    memset(table, 0, SIMPLEFS_INODE_TABLE_BLOCKS * SIMPLEFS_BLOCK_SIZE);
    memcpy(table, simplefs.inodes, sizeof(simplefs.inodes));
    result = write_sectors(SIMPLEFS_INODE_TABLE_LBA, table,
                           SIMPLEFS_INODE_TABLE_BLOCKS);

    return result;
}

static int load_inode_table(void)
{
    uint8_t *table = (uint8_t *)kmalloc_aligned(
        SIMPLEFS_INODE_TABLE_BLOCKS * SIMPLEFS_BLOCK_SIZE, SIMPLEFS_BLOCK_SIZE);
    int result;

    if (table == 0) {
        return -1;
    }

    result = read_sectors(SIMPLEFS_INODE_TABLE_LBA, table,
                          SIMPLEFS_INODE_TABLE_BLOCKS);
    if (result == 0) {
        memcpy(simplefs.inodes, table, sizeof(simplefs.inodes));
    }

    return result;
}

static int write_bitmap(void)
{
    return write_sectors(SIMPLEFS_BITMAP_LBA, simplefs.bitmap,
                         SIMPLEFS_BITMAP_BLOCKS);
}

static int load_bitmap(void)
{
    return read_sectors(SIMPLEFS_BITMAP_LBA, simplefs.bitmap,
                        SIMPLEFS_BITMAP_BLOCKS);
}

static int write_superblock(void)
{
    uint8_t *sector = (uint8_t *)kmalloc_aligned(SIMPLEFS_BLOCK_SIZE,
                                                 SIMPLEFS_BLOCK_SIZE);
    int result;

    if (sector == 0) {
        return -1;
    }

    simplefs.super.checksum = super_checksum(&simplefs.super);
    memset(sector, 0, SIMPLEFS_BLOCK_SIZE);
    memcpy(sector, &simplefs.super, sizeof(simplefs.super));
    result = write_sectors(0, sector, 1);

    return result;
}

static int validate_superblock(void)
{
    const struct simplefs_superblock *super = &simplefs.super;

    if (memcmp(super->magic, SIMPLEFS_MAGIC, 8) != 0) {
        return 0;
    }
    if (super->version != SIMPLEFS_VERSION ||
        super->block_size != SIMPLEFS_BLOCK_SIZE ||
        super->inode_count != SIMPLEFS_MAX_INODES ||
        super->inode_table_lba != SIMPLEFS_INODE_TABLE_LBA ||
        super->inode_table_blocks != SIMPLEFS_INODE_TABLE_BLOCKS ||
        super->bitmap_lba != SIMPLEFS_BITMAP_LBA ||
        super->bitmap_blocks != SIMPLEFS_BITMAP_BLOCKS ||
        super->data_lba != SIMPLEFS_DATA_LBA ||
        super->root_inode != SIMPLEFS_ROOT_INODE) {
        return 0;
    }
    if (super->total_blocks <= super->data_lba ||
        super->total_blocks > SIMPLEFS_MAX_BLOCKS) {
        return 0;
    }
    if (super->checksum != super_checksum(super)) {
        return 0;
    }

    return 1;
}

static int format_filesystem(void)
{
    uint64_t capacity = block_capacity();
    uint32_t total_blocks;

    if (capacity < SIMPLEFS_DATA_LBA + 8u) {
        return -1;
    }

    total_blocks = capacity > SIMPLEFS_MAX_BLOCKS
                       ? SIMPLEFS_MAX_BLOCKS
                       : (uint32_t)capacity;

    memset(&simplefs.super, 0, sizeof(simplefs.super));
    memset(simplefs.inodes, 0, sizeof(simplefs.inodes));
    memset(simplefs.bitmap, 0, sizeof(simplefs.bitmap));

    memcpy(simplefs.super.magic, SIMPLEFS_MAGIC, 8);
    simplefs.super.version = SIMPLEFS_VERSION;
    simplefs.super.block_size = SIMPLEFS_BLOCK_SIZE;
    simplefs.super.total_blocks = total_blocks;
    simplefs.super.inode_count = SIMPLEFS_MAX_INODES;
    simplefs.super.inode_table_lba = SIMPLEFS_INODE_TABLE_LBA;
    simplefs.super.inode_table_blocks = SIMPLEFS_INODE_TABLE_BLOCKS;
    simplefs.super.bitmap_lba = SIMPLEFS_BITMAP_LBA;
    simplefs.super.bitmap_blocks = SIMPLEFS_BITMAP_BLOCKS;
    simplefs.super.data_lba = SIMPLEFS_DATA_LBA;
    simplefs.super.root_inode = SIMPLEFS_ROOT_INODE;
    simplefs.super.used_inodes = 1;
    simplefs.super.generation = 1;

    simplefs.inodes[SIMPLEFS_ROOT_INODE].used = 1;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].type = SIMPLEFS_TYPE_DIR;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].mode = 0755u;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].parent = SIMPLEFS_ROOT_INODE;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].size = 0;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].first_block = 0;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].block_count = 0;
    simplefs.inodes[SIMPLEFS_ROOT_INODE].name[0] = '/';
    simplefs.inodes[SIMPLEFS_ROOT_INODE].name[1] = '\0';

    {
        uint64_t scratch = capacity > 2 ? capacity / 2 : 0;

        if (scratch >= SIMPLEFS_DATA_LBA && scratch < total_blocks) {
            block_set((uint32_t)(scratch - SIMPLEFS_DATA_LBA), 1);
        }
    }

    if (write_inode_table() != 0) {
        return -1;
    }
    if (write_bitmap() != 0) {
        return -1;
    }
    if (write_superblock() != 0) {
        return -1;
    }

    simplefs.ready = 1;
    simplefs.fresh = 1;

    return 0;
}

static int block_is_used(uint32_t data_index)
{
    return (simplefs.bitmap[data_index / 8u] >> (data_index % 8u)) & 1u;
}

static void block_set(uint32_t data_index, int used)
{
    uint8_t mask = (uint8_t)(1u << (data_index % 8u));

    if (used) {
        simplefs.bitmap[data_index / 8u] |= mask;
    } else {
        simplefs.bitmap[data_index / 8u] &= (uint8_t)~mask;
    }
}

static int allocate_blocks(uint32_t count, uint32_t *out_first)
{
    uint32_t data_blocks = simplefs.super.total_blocks - SIMPLEFS_DATA_LBA;
    uint32_t run = 0;
    uint32_t start = 0;

    if (out_first == 0) {
        return -1;
    }
    if (count == 0) {
        *out_first = 0;
        return 0;
    }
    if (count > data_blocks) {
        return -1;
    }

    for (uint32_t index = 0; index < data_blocks; ++index) {
        if (block_is_used(index) == 0) {
            if (run == 0) {
                start = index;
            }
            ++run;
            if (run == count) {
                for (uint32_t mark = 0; mark < count; ++mark) {
                    block_set(start + mark, 1);
                }
                *out_first = SIMPLEFS_DATA_LBA + start;
                return 0;
            }
        } else {
            run = 0;
        }
    }

    return -1;
}

static void free_blocks(uint32_t first_block, uint32_t count)
{
    if (first_block < SIMPLEFS_DATA_LBA) {
        return;
    }

    for (uint32_t index = 0; index < count; ++index) {
        uint32_t data_index = first_block - SIMPLEFS_DATA_LBA + index;

        if (data_index < simplefs.super.total_blocks - SIMPLEFS_DATA_LBA) {
            block_set(data_index, 0);
        }
    }
}

static int find_inode(const char *name)
{
    for (uint32_t index = 1; index < SIMPLEFS_MAX_INODES; ++index) {
        if (simplefs.inodes[index].used != 0 &&
            simplefs.inodes[index].type == SIMPLEFS_TYPE_FILE &&
            vfs_streq(simplefs.inodes[index].name, name)) {
            return (int)index;
        }
    }

    return -1;
}

static int allocate_inode(const char *name)
{
    for (uint32_t index = 1; index < SIMPLEFS_MAX_INODES; ++index) {
        if (simplefs.inodes[index].used == 0) {
            struct simplefs_inode *inode = &simplefs.inodes[index];
            size_t length = vfs_strlen(name);

            if (length >= SIMPLEFS_NAME_MAX) {
                length = SIMPLEFS_NAME_MAX - 1;
            }

            memset(inode, 0, sizeof(*inode));
            inode->used = 1;
            inode->type = SIMPLEFS_TYPE_FILE;
            inode->mode = 0644u;
            inode->parent = SIMPLEFS_ROOT_INODE;
            memcpy(inode->name, name, length);
            inode->name[length] = '\0';

            return (int)index;
        }
    }

    return -1;
}

static int sync_inode(struct vfs_node *node)
{
    int index;
    struct simplefs_inode *inode;
    uint32_t needed;

    if (simplefs.ready == 0 || node == 0) {
        return -1;
    }

    index = find_inode(node->name);
    if (index < 0) {
        index = allocate_inode(node->name);
        if (index < 0) {
            return -1;
        }
    }

    inode = &simplefs.inodes[index];
    needed = (uint32_t)((node->size + SIMPLEFS_BLOCK_SIZE - 1u) /
                        SIMPLEFS_BLOCK_SIZE);

    if (needed > inode->block_count || (needed > 0 && inode->first_block == 0)) {
        uint32_t first_block = 0;

        if (allocate_blocks(needed, &first_block) != 0) {
            return -1;
        }
        if (inode->block_count > 0) {
            free_blocks(inode->first_block, inode->block_count);
        }
        inode->first_block = first_block;
        inode->block_count = needed;
    } else if (needed < inode->block_count) {
        free_blocks(inode->first_block + needed,
                    inode->block_count - needed);
        inode->block_count = needed;
        if (needed == 0) {
            inode->first_block = 0;
        }
    }

    inode->used = 1;
    inode->type = SIMPLEFS_TYPE_FILE;
    inode->mode = node->mode;
    inode->parent = SIMPLEFS_ROOT_INODE;
    inode->size = node->size;

    {
        size_t length = vfs_strlen(node->name);

        if (length >= SIMPLEFS_NAME_MAX) {
            length = SIMPLEFS_NAME_MAX - 1;
        }
        memset(inode->name, 0, SIMPLEFS_NAME_MAX);
        memcpy(inode->name, node->name, length);
    }

    if (needed > 0) {
        uint8_t *buffer = (uint8_t *)kmalloc_aligned(
            needed * SIMPLEFS_BLOCK_SIZE, SIMPLEFS_BLOCK_SIZE);

        if (buffer == 0) {
            return -1;
        }
        memset(buffer, 0, needed * SIMPLEFS_BLOCK_SIZE);
        memcpy(buffer, node->data, (size_t)node->size);
        if (write_sectors(inode->first_block, buffer, needed) != 0) {
            return -1;
        }
    }

    simplefs.super.used_inodes = count_used_inodes();
    ++simplefs.super.generation;

    if (write_inode_table() != 0 || write_bitmap() != 0 ||
        write_superblock() != 0) {
        return -1;
    }

    return 0;
}

static int simplefs_read(struct vfs_node *node, uint64_t offset, void *buffer,
                         uint32_t length, uint32_t *out_length)
{
    return vfs_node_read_data_unchecked(node, offset, buffer, length, out_length);
}

static int simplefs_write(struct vfs_node *node, uint64_t offset,
                          const void *buffer, uint32_t length,
                          uint32_t *out_length)
{
    int result = vfs_node_write_data_unchecked(node, offset, buffer, length, out_length);

    if (result != 0) {
        return result;
    }

    return sync_inode(node);
}

static int simplefs_truncate(struct vfs_node *node, uint64_t size)
{
    int result = vfs_node_truncate_data_unchecked(node, size);

    if (result != 0) {
        return result;
    }

    return sync_inode(node);
}

static int simplefs_remove(struct vfs_node *node)
{
    int index = find_inode(node->name);

    if (index < 0) {
        return 0;
    }

    if (simplefs.inodes[index].block_count > 0) {
        free_blocks(simplefs.inodes[index].first_block,
                    simplefs.inodes[index].block_count);
    }
    memset(&simplefs.inodes[index], 0, sizeof(simplefs.inodes[index]));

    simplefs.super.used_inodes = count_used_inodes();
    ++simplefs.super.generation;

    if (write_inode_table() != 0 || write_bitmap() != 0 ||
        write_superblock() != 0) {
        return -1;
    }

    return 0;
}

static const struct vfs_ops simplefs_file_ops = {
    simplefs_read,
    simplefs_write,
    simplefs_truncate,
    simplefs_remove,
    0,
    0,
    0,
    0,
    0
};

const struct vfs_ops *simplefs_ops(void)
{
    return &simplefs_file_ops;
}

int simplefs_ready(void)
{
    return simplefs.ready;
}

static int load_file_node(struct vfs_node *root, uint32_t index)
{
    const struct simplefs_inode *inode = &simplefs.inodes[index];
    struct vfs_node *node;
    uint32_t blocks;

    if (inode->used == 0 || inode->type != SIMPLEFS_TYPE_FILE) {
        return 0;
    }
    if (inode->size > 0x7FFFFFFFULL) {
        return -1;
    }

    blocks = inode->block_count;
    if (blocks == 0 && inode->size > 0) {
        return -1;
    }
    if (inode->size > (uint64_t)blocks * SIMPLEFS_BLOCK_SIZE) {
        return -1;
    }
    if (blocks > 0 &&
        (inode->first_block < SIMPLEFS_DATA_LBA ||
         inode->first_block + blocks > simplefs.super.total_blocks)) {
        return -1;
    }

    node = vfs_node_create(inode->name, VFS_NODE_FILE, inode->mode);
    if (node == 0) {
        return -1;
    }
    node->ops = &simplefs_file_ops;

    if (inode->size > 0) {
        uint8_t *data = (uint8_t *)kmalloc_aligned(
            (size_t)blocks * SIMPLEFS_BLOCK_SIZE, SIMPLEFS_BLOCK_SIZE);

        if (data == 0) {
            return -1;
        }
        if (read_sectors(inode->first_block, data, blocks) != 0) {
            return -1;
        }
        node->data = data;
        node->capacity = blocks * SIMPLEFS_BLOCK_SIZE;
        node->size = inode->size;
    }

    if (vfs_node_add_child(root, node) != 0) {
        return -1;
    }

    return 0;
}

int simplefs_mount(struct vfs *vfs, const char *mountpoint, int *out_fresh)
{
    uint8_t *sector;
    struct vfs_node *root;

    if (vfs == 0 || mountpoint == 0) {
        return -1;
    }
    if (block_ready() == 0) {
        return -1;
    }

    simplefs.ready = 0;
    simplefs.fresh = 0;

    sector = (uint8_t *)kmalloc_aligned(SIMPLEFS_BLOCK_SIZE,
                                        SIMPLEFS_BLOCK_SIZE);
    if (sector == 0) {
        return -1;
    }
    if (read_sectors(0, sector, 1) != 0) {
        return -1;
    }
    memcpy(&simplefs.super, sector, sizeof(simplefs.super));

    if (validate_superblock() != 0) {
        if (load_inode_table() != 0) {
            return -1;
        }
        if (load_bitmap() != 0) {
            return -1;
        }
        if (simplefs.inodes[SIMPLEFS_ROOT_INODE].used == 0 ||
            simplefs.inodes[SIMPLEFS_ROOT_INODE].type != SIMPLEFS_TYPE_DIR) {
            if (format_filesystem() != 0) {
                return -1;
            }
        } else {
            simplefs.ready = 1;
            simplefs.fresh = 0;
        }
    } else {
        if (format_filesystem() != 0) {
            return -1;
        }
    }

    root = vfs_node_create_root("/", VFS_NODE_DIR, 0755u);
    if (root == 0) {
        return -1;
    }
    root->ops = &simplefs_file_ops;

    for (uint32_t index = 1; index < SIMPLEFS_MAX_INODES; ++index) {
        if (load_file_node(root, index) != 0) {
            return -1;
        }
    }

    if (vfs_mount(vfs, mountpoint, root, "simplefs", 1,
                  &simplefs_file_ops) != 0) {
        return -1;
    }
    vfs_node_release(root);

    if (out_fresh != 0) {
        *out_fresh = simplefs.fresh;
    }

    return 0;
}
