#include "ext2.h"

#include "block.h"
#include "heap.h"
#include "memutil.h"
#include "smp.h"

#define EXT2_MAGIC 0xEF53u
#define EXT2_MAX_BLOCK_SIZE 4096u
#define EXT2_MAX_GDT_BYTES (4u * 1024u * 1024u)
#define EXT2_MAX_GROUPS (EXT2_MAX_GDT_BYTES / 32u)
#define EXT2_HEAP_RESERVE (64u * 1024u)
#define EXT2_SECTOR_SIZE 512u

#define EXT2_INCOMPAT_SUPPORTED (0x0002u | 0x0200u)
#define EXT2_RO_COMPAT_LARGE_FILE 0x0002u

#define EXT2_S_IFMT 0xF000u
#define EXT2_S_IFDIR 0x4000u
#define EXT2_S_IFREG 0x8000u
#define EXT2_S_IFCHR 0x2000u
#define EXT2_S_IFBLK 0x6000u

struct ext2_superblock {
    uint32_t inodes_count;
    uint32_t blocks_count;
    uint32_t r_blocks_count;
    uint32_t free_blocks_count;
    uint32_t free_inodes_count;
    uint32_t first_data_block;
    uint32_t log_block_size;
    uint32_t log_frag_size;
    uint32_t blocks_per_group;
    uint32_t frags_per_group;
    uint32_t inodes_per_group;
    uint32_t mtime;
    uint32_t wtime;
    uint16_t mnt_count;
    uint16_t max_mnt_count;
    uint16_t magic;
    uint16_t state;
    uint16_t errors;
    uint16_t minor_rev_level;
    uint32_t lastcheck;
    uint32_t checkinterval;
    uint32_t creator_os;
    uint32_t rev_level;
    uint16_t def_resuid;
    uint16_t def_resgid;
    uint32_t first_ino;
    uint16_t inode_size;
    uint16_t block_group_nr;
    uint32_t feature_compat;
    uint32_t feature_incompat;
    uint32_t feature_ro_compat;
} __attribute__((packed));

struct ext2_group_desc {
    uint32_t block_bitmap;
    uint32_t inode_bitmap;
    uint32_t inode_table;
    uint16_t free_blocks_count;
    uint16_t free_inodes_count;
    uint16_t used_dirs_count;
    uint16_t flags;
    uint32_t exclude_bitmap;
    uint16_t block_bitmap_csum;
    uint16_t inode_bitmap_csum;
    uint16_t itable_unused;
    uint16_t checksum;
} __attribute__((packed));

struct ext2_inode {
    uint16_t mode;
    uint16_t uid;
    uint32_t size_lo;
    uint32_t atime;
    uint32_t ctime;
    uint32_t mtime;
    uint32_t dtime;
    uint16_t gid;
    uint16_t links_count;
    uint32_t blocks_lo;
    uint32_t flags;
    uint32_t osd1;
    uint32_t block[15];
    uint32_t generation;
    uint32_t file_acl;
    uint32_t size_high;
    uint32_t faddr;
    uint8_t osd2[12];
} __attribute__((packed));

struct ext2_dir_header {
    uint32_t inode;
    uint16_t rec_len;
    uint8_t name_len;
    uint8_t file_type;
} __attribute__((packed));

struct ext2_node_info {
    uint32_t inode_no;
    uint32_t mode;
    uint64_t size;
    int dir_loaded;
};

struct ext2_state {
    int ready;
    uint32_t block_size;
    uint32_t sectors_per_block;
    uint32_t blocks_count;
    uint32_t inodes_count;
    uint32_t blocks_per_group;
    uint32_t inodes_per_group;
    uint32_t inode_size;
    uint32_t first_data_block;
    uint32_t group_count;
    int large_file;
    struct ext2_stats stats;
};

static struct ext2_state ext2;
static struct ext2_group_desc *ext2_groups;
static uint32_t ext2_groups_capacity;
static struct vfs_node ext2_root_node;
static struct ext2_node_info ext2_root_info;
static uint8_t ext2_io_buf[EXT2_MAX_BLOCK_SIZE]
    __attribute__((aligned(EXT2_MAX_BLOCK_SIZE)));
static uint8_t ext2_inode_buf[EXT2_MAX_BLOCK_SIZE]
    __attribute__((aligned(EXT2_MAX_BLOCK_SIZE)));
static uint32_t ext2_ind_ptrs[3][EXT2_MAX_BLOCK_SIZE / 4];
static struct smp_spinlock ext2_lock;

static uint32_t read_le32(const uint8_t *data)
{
    return (uint32_t)data[0] | ((uint32_t)data[1] << 8) |
           ((uint32_t)data[2] << 16) | ((uint32_t)data[3] << 24);
}

static int ext2_read_block(uint32_t block, void *buffer)
{
    uint64_t lba;

    if (block >= ext2.blocks_count || ext2.block_size == 0) {
        return -1;
    }

    lba = (uint64_t)block * ext2.sectors_per_block;

    return block_read(lba, buffer, ext2.sectors_per_block);
}

static int ext2_read_superblock(struct ext2_superblock *super)
{
    uint8_t buffer[1024];

    if (block_read(2, buffer, 2) != 0) {
        return -1;
    }
    memcpy(super, buffer, sizeof(*super));

    return 0;
}

static int ext2_load_superblock(void)
{
    struct ext2_superblock super;
    uint32_t block_size;
    uint32_t inode_size;
    uint64_t groups;

    if (ext2_read_superblock(&super) != 0) {
        return -1;
    }
    if (super.magic != EXT2_MAGIC) {
        return 1;
    }
    if (super.inodes_count == 0 || super.blocks_count == 0 ||
        super.blocks_per_group == 0 || super.inodes_per_group == 0) {
        return -1;
    }
    if (super.log_block_size > 2) {
        return -1;
    }
    if ((super.feature_incompat & ~EXT2_INCOMPAT_SUPPORTED) != 0) {
        return -1;
    }

    block_size = 1024u << super.log_block_size;
    if (super.first_data_block != (block_size == 1024u ? 1u : 0u) ||
        super.blocks_count <= super.first_data_block) {
        return -1;
    }
    if (super.blocks_per_group > block_size * 8u ||
        super.inodes_per_group > block_size * 8u) {
        return -1;
    }

    inode_size = super.rev_level == 0 ? 128u : super.inode_size;
    if (inode_size < 128u || inode_size > block_size ||
        (block_size % inode_size) != 0) {
        return -1;
    }

    groups = (uint64_t)(super.blocks_count - super.first_data_block);
    groups = (groups + super.blocks_per_group - 1u) / super.blocks_per_group;
    if (groups == 0 || groups > EXT2_MAX_GROUPS) {
        return -1;
    }
    if ((uint64_t)super.inodes_count >
        groups * (uint64_t)super.inodes_per_group) {
        return -1;
    }
    if ((uint64_t)super.blocks_count * (block_size / EXT2_SECTOR_SIZE) >
        block_capacity()) {
        return -1;
    }

    ext2.block_size = block_size;
    ext2.sectors_per_block = block_size / EXT2_SECTOR_SIZE;
    ext2.blocks_count = super.blocks_count;
    ext2.inodes_count = super.inodes_count;
    ext2.blocks_per_group = super.blocks_per_group;
    ext2.inodes_per_group = super.inodes_per_group;
    ext2.first_data_block = super.first_data_block;
    ext2.inode_size = inode_size;
    ext2.large_file =
        (super.feature_ro_compat & EXT2_RO_COMPAT_LARGE_FILE) != 0;
    ext2.group_count = (uint32_t)groups;

    return 0;
}

static int ext2_load_group_descriptors(void)
{
    uint32_t table_block = ext2.first_data_block + 1u;
    size_t table_bytes = (size_t)ext2.group_count * sizeof(*ext2_groups);
    uint32_t copied = 0;
    uint64_t inode_table_blocks;

    if (table_bytes == 0 || table_bytes > EXT2_MAX_GDT_BYTES) {
        return -1;
    }
    if (ext2_groups == 0 || ext2_groups_capacity < ext2.group_count) {
        if (heap_free_space() < EXT2_HEAP_RESERVE + table_bytes) {
            return -1;
        }
        ext2_groups = (struct ext2_group_desc *)kzalloc(table_bytes);
        if (ext2_groups == 0) {
            return -1;
        }
        ext2_groups_capacity = ext2.group_count;
    }

    while (copied < table_bytes) {
        uint32_t chunk = (uint32_t)(table_bytes - copied);

        if (chunk > ext2.block_size) {
            chunk = ext2.block_size;
        }
        if (ext2_read_block(table_block, ext2_io_buf) != 0) {
            return -1;
        }
        memcpy((uint8_t *)ext2_groups + copied, ext2_io_buf, chunk);
        copied += chunk;
        ++table_block;
    }

    inode_table_blocks =
        ((uint64_t)ext2.inodes_per_group * ext2.inode_size +
         ext2.block_size - 1u) /
        ext2.block_size;
    for (uint32_t group = 0; group < ext2.group_count; ++group) {
        struct ext2_group_desc *descriptor = &ext2_groups[group];

        if (descriptor->block_bitmap == 0 ||
            descriptor->block_bitmap >= ext2.blocks_count ||
            descriptor->inode_bitmap == 0 ||
            descriptor->inode_bitmap >= ext2.blocks_count ||
            descriptor->inode_table == 0 ||
            (uint64_t)descriptor->inode_table + inode_table_blocks >
                ext2.blocks_count) {
            return -1;
        }
    }

    return 0;
}

static int ext2_read_inode(uint32_t inode_no, struct ext2_inode *inode)
{
    uint32_t group;
    uint32_t index;
    uint32_t table_block;
    uint64_t byte_offset;
    uint32_t block_offset;
    uint64_t block64;

    if (inode_no == 0 || inode_no > ext2.inodes_count ||
        ext2_groups == 0) {
        return -1;
    }

    group = (inode_no - 1u) / ext2.inodes_per_group;
    index = (inode_no - 1u) % ext2.inodes_per_group;
    if (group >= ext2.group_count) {
        return -1;
    }

    table_block = ext2_groups[group].inode_table;
    byte_offset = (uint64_t)index * ext2.inode_size;
    block_offset = (uint32_t)(byte_offset % ext2.block_size);
    if (block_offset + sizeof(*inode) > ext2.block_size) {
        return -1;
    }
    block64 = (uint64_t)table_block + byte_offset / ext2.block_size;
    if (block64 >= ext2.blocks_count) {
        return -1;
    }
    if (ext2_read_block((uint32_t)block64, ext2_inode_buf) != 0) {
        return -1;
    }

    memcpy(inode, ext2_inode_buf + block_offset, sizeof(*inode));
    ++ext2.stats.inode_loads;

    return 0;
}

static uint64_t ext2_inode_size(const struct ext2_inode *inode)
{
    uint64_t size = inode->size_lo;

    if ((inode->mode & EXT2_S_IFMT) == EXT2_S_IFREG && ext2.large_file != 0) {
        size |= (uint64_t)inode->size_high << 32;
    }

    return size;
}

static int ext2_indirect(uint32_t block, uint64_t index, uint32_t depth,
                         uint32_t *out)
{
    uint32_t count = ext2.block_size / 4u;
    uint64_t divisor = 1;
    uint64_t slot;
    uint32_t next;

    for (uint32_t level = 1; level < depth; ++level) {
        divisor *= count;
    }
    slot = index / divisor;
    if (slot >= count) {
        return -1;
    }
    if (block == 0) {
        *out = 0;
        return 0;
    }
    if (ext2_read_block(block, ext2_io_buf) != 0) {
        return -1;
    }
    for (uint32_t pointer = 0; pointer < count; ++pointer) {
        ext2_ind_ptrs[depth - 1][pointer] =
            read_le32(ext2_io_buf + pointer * 4u);
    }

    next = ext2_ind_ptrs[depth - 1][slot];
    if (next == 0) {
        *out = 0;
        return 0;
    }
    if (depth == 1) {
        *out = next;
        return 0;
    }

    return ext2_indirect(next, index % divisor, depth - 1u, out);
}

static int ext2_bmap(const struct ext2_inode *inode, uint64_t file_block,
                     uint32_t *out)
{
    uint64_t indirect = ext2.block_size / 4u;
    uint64_t span;

    if (file_block < 12u) {
        *out = inode->block[file_block];
        return 0;
    }
    file_block -= 12u;

    if (file_block < indirect) {
        return ext2_indirect(inode->block[12], file_block, 1, out);
    }
    file_block -= indirect;

    span = indirect * indirect;
    if (file_block < span) {
        return ext2_indirect(inode->block[13], file_block, 2, out);
    }
    file_block -= span;

    span *= indirect;
    if (file_block < span) {
        return ext2_indirect(inode->block[14], file_block, 3, out);
    }

    return -1;
}

static int ext2_name_is_dot(const char *name, uint8_t length)
{
    if (length == 1u && name[0] == '.') {
        return 1;
    }
    if (length == 2u && name[0] == '.' && name[1] == '.') {
        return 1;
    }

    return 0;
}

static int ext2_name_is_valid(const char *name, uint8_t length)
{
    if (length == 0 || length >= VFS_NAME_MAX) {
        return 0;
    }

    for (uint8_t index = 0; index < length; ++index) {
        uint8_t byte = (uint8_t)name[index];

        if (byte == 0 || byte == '/' || byte < 0x20u || byte == 0x7Fu) {
            return 0;
        }
    }

    return 1;
}

static enum vfs_node_type ext2_node_type(uint32_t mode)
{
    uint32_t format = mode & EXT2_S_IFMT;

    if (format == EXT2_S_IFDIR) {
        return VFS_NODE_DIR;
    }
    if (format == EXT2_S_IFCHR || format == EXT2_S_IFBLK) {
        return VFS_NODE_DEV;
    }

    return VFS_NODE_FILE;
}

static int ext2_inode_is_ancestor(struct vfs_node *directory,
                                  uint32_t inode_no)
{
    struct vfs_node *cursor = directory;
    unsigned depth = 0;

    while (cursor != 0 && depth < VFS_MAX_SEGMENTS * 4u) {
        struct ext2_node_info *cursor_info =
            (struct ext2_node_info *)cursor->private;

        if (cursor_info != 0 && cursor_info->inode_no == inode_no) {
            return 1;
        }
        cursor = cursor->parent;
        ++depth;
    }

    return 0;
}

static int ext2_subtree_has_inode(struct vfs_node *node, uint32_t inode_no,
                                  unsigned depth)
{
    struct vfs_node *child;

    if (node == 0 || depth > VFS_MAX_SEGMENTS * 4u) {
        return 0;
    }

    for (child = node->first_child; child != 0; child = child->next_sibling) {
        struct ext2_node_info *child_info =
            (struct ext2_node_info *)child->private;

        if (child_info != 0 && child_info->inode_no == inode_no) {
            return 1;
        }
        if (child->type == VFS_NODE_DIR &&
            ext2_subtree_has_inode(child, inode_no, depth + 1u) != 0) {
            return 1;
        }
    }

    return 0;
}

static int ext2_add_child(struct vfs_node *parent, uint32_t inode_no,
                          const char *name, uint8_t name_len)
{
    struct ext2_inode inode;
    struct ext2_node_info *info;
    struct vfs_node *node;
    char child_name[VFS_NAME_MAX];
    enum vfs_node_type type;
    uint32_t format;

    if (parent == 0 || parent->type != VFS_NODE_DIR) {
        return -1;
    }
    if (name_len == 0 || name_len >= VFS_NAME_MAX ||
        ext2_name_is_valid(name, name_len) == 0) {
        ++ext2.stats.dir_entries_skipped;
        return 0;
    }
    if (ext2_read_inode(inode_no, &inode) != 0) {
        ++ext2.stats.dir_entries_skipped;
        return 0;
    }

    format = inode.mode & EXT2_S_IFMT;
    if (format != EXT2_S_IFDIR && format != EXT2_S_IFREG &&
        format != EXT2_S_IFCHR && format != EXT2_S_IFBLK) {
        ++ext2.stats.special_entries_skipped;
        return 0;
    }

    memcpy(child_name, name, name_len);
    child_name[name_len] = '\0';

    {
        struct vfs_node *existing =
            vfs_node_find_child(parent, child_name);

        if (existing != 0) {
            vfs_node_release(existing);
            return 0;
        }
    }

    if (ext2_inode_is_ancestor(parent, inode_no) != 0) {
        ++ext2.stats.dir_entries_skipped;
        return 0;
    }

    type = ext2_node_type(inode.mode);
    if (type == VFS_NODE_DIR) {
        struct vfs_node *root = parent;
        unsigned depth = 0;

        while (root->parent != 0 && depth < VFS_MAX_SEGMENTS * 4u) {
            root = root->parent;
            ++depth;
        }
        if (ext2_subtree_has_inode(root, inode_no, 0) != 0) {
            ++ext2.stats.dir_entries_skipped;
            return 0;
        }
    }

    if (heap_free_space() <
        sizeof(struct vfs_node) + sizeof(struct ext2_node_info) +
            EXT2_HEAP_RESERVE) {
        return -1;
    }

    node = vfs_node_create(child_name, type, inode.mode & 07777u);
    if (node == 0) {
        return -1;
    }

    info = (struct ext2_node_info *)kzalloc(sizeof(*info));
    if (info == 0) {
        return -1;
    }
    info->inode_no = inode_no;
    info->mode = inode.mode;
    info->size = ext2_inode_size(&inode);
    node->private = info;
    node->ops = ext2_ops();
    node->size = info->size;

    if (vfs_node_add_child(parent, node) != 0) {
        return -1;
    }

    ++ext2.stats.nodes_cached;

    return 1;
}

static int ext2_load_directory(struct vfs_node *directory)
{
    struct ext2_node_info *info =
        (struct ext2_node_info *)directory->private;
    struct ext2_inode inode;
    struct vfs_node *cursor;
    uint64_t size;
    uint64_t block_count;
    uint32_t block_size = ext2.block_size;
    uint32_t child_count = 0;
    int stop = 0;
    int complete = 1;

    if (info == 0) {
        return -1;
    }
    if (info->dir_loaded != 0) {
        return 0;
    }
    if (ext2_read_inode(info->inode_no, &inode) != 0) {
        return -1;
    }
    if ((inode.mode & EXT2_S_IFMT) != EXT2_S_IFDIR) {
        return -1;
    }

    for (cursor = directory->first_child; cursor != 0;
         cursor = cursor->next_sibling) {
        ++child_count;
    }

    size = ext2_inode_size(&inode);
    if (size > EXT2_MAX_DIR_BYTES) {
        size = EXT2_MAX_DIR_BYTES;
        ++ext2.stats.dir_entries_truncated;
    }
    block_count = (size + block_size - 1u) / block_size;

    for (uint64_t block_index = 0; block_index < block_count; ++block_index) {
        uint32_t physical = 0;
        uint32_t offset = 0;
        uint64_t block_start = block_index * block_size;
        uint32_t valid = block_size;

        if (size - block_start < valid) {
            valid = (uint32_t)(size - block_start);
        }

        if (ext2_bmap(&inode, block_index, &physical) != 0) {
            ++ext2.stats.dir_blocks_skipped;
            complete = 0;
            continue;
        }
        if (physical == 0) {
            memset(ext2_io_buf, 0, block_size);
        } else if (physical >= ext2.blocks_count ||
                   ext2_read_block(physical, ext2_io_buf) != 0) {
            ++ext2.stats.dir_blocks_skipped;
            complete = 0;
            continue;
        }

        while (offset + sizeof(struct ext2_dir_header) <= valid) {
            struct ext2_dir_header entry;
            uint32_t inode_no;
            uint16_t rec_len;
            uint8_t name_len;

            memcpy(&entry, ext2_io_buf + offset, sizeof(entry));
            inode_no = entry.inode;
            rec_len = entry.rec_len;
            name_len = entry.name_len;

            if (rec_len < sizeof(struct ext2_dir_header) ||
                (rec_len & 3u) != 0 || offset + rec_len > valid) {
                ++ext2.stats.dir_entries_skipped;
                complete = 0;
                break;
            }
            if (inode_no != 0 && name_len != 0) {
                const char *name =
                    (const char *)(ext2_io_buf + offset +
                                   sizeof(struct ext2_dir_header));

                if (name_len >
                    rec_len - sizeof(struct ext2_dir_header)) {
                    ++ext2.stats.dir_entries_skipped;
                } else if (ext2_name_is_valid(name, name_len) == 0) {
                    ++ext2.stats.dir_entries_skipped;
                } else if (!ext2_name_is_dot(name, name_len)) {
                    int added;

                    if (child_count >= EXT2_MAX_DIR_ENTRIES) {
                        ++ext2.stats.dir_entries_truncated;
                        complete = 0;
                        stop = 1;
                        break;
                    }
                    added = ext2_add_child(directory, inode_no, name,
                                           name_len);
                    if (added > 0) {
                        ++child_count;
                    } else if (added < 0) {
                        ++ext2.stats.dir_entries_truncated;
                        complete = 0;
                        stop = 1;
                        break;
                    }
                }
            }

            offset += rec_len;
        }

        if (stop != 0) {
            break;
        }
    }

    if (complete != 0) {
        info->dir_loaded = 1;
    } else {
        ++ext2.stats.dir_incomplete_scans;
    }
    ++ext2.stats.dir_scans;

    return 0;
}

static int ext2_lookup_locked(struct vfs_node *directory, const char *name)
{
    if (name == 0) {
        return -1;
    }

    ++ext2.stats.lookup_misses;

    if (ext2_load_directory(directory) != 0) {
        return -1;
    }

    {
        struct vfs_node *existing =
            vfs_node_find_child(directory, name);

        if (existing != 0) {
            vfs_node_release(existing);
            return 0;
        }
    }
    return -1;
}

static int ext2_readdir_locked(struct vfs_node *directory)
{
    return ext2_load_directory(directory);
}

static int ext2_read_locked(struct vfs_node *node, uint64_t offset, void *buffer,
                            uint32_t length, uint32_t *out_length)
{
    struct ext2_node_info *info;
    struct ext2_inode inode;
    uint64_t size;
    uint64_t position;
    uint8_t *destination = (uint8_t *)buffer;
    uint32_t remaining = length;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    *out_length = 0;
    if (length > 0 && buffer == 0) {
        return -1;
    }

    info = (struct ext2_node_info *)node->private;
    if (info == 0 || ext2_read_inode(info->inode_no, &inode) != 0) {
        return -1;
    }
    if ((inode.mode & EXT2_S_IFMT) != EXT2_S_IFREG) {
        return -1;
    }

    size = ext2_inode_size(&inode);
    if (offset >= size) {
        return 0;
    }
    if ((uint64_t)length > size - offset) {
        remaining = (uint32_t)(size - offset);
    }

    position = offset;
    while (remaining > 0) {
        uint64_t file_block = position / ext2.block_size;
        uint32_t block_offset = (uint32_t)(position % ext2.block_size);
        uint32_t chunk = ext2.block_size - block_offset;
        uint32_t physical = 0;

        if (chunk > remaining) {
            chunk = remaining;
        }
        if (ext2_bmap(&inode, file_block, &physical) != 0) {
            ++ext2.stats.bad_block_reads;
            memset(destination, 0, chunk);
        } else if (physical == 0) {
            memset(destination, 0, chunk);
        } else if (physical >= ext2.blocks_count) {
            ++ext2.stats.bad_block_reads;
            memset(destination, 0, chunk);
        } else {
            if (ext2_read_block(physical, ext2_io_buf) != 0) {
                return -1;
            }
            memcpy(destination, ext2_io_buf + block_offset, chunk);
        }

        destination += chunk;
        position += chunk;
        remaining -= chunk;
    }

    *out_length = (uint32_t)(position - offset);
    ext2.stats.bytes_read += *out_length;

    return 0;
}

static int ext2_write(struct vfs_node *node, uint64_t offset,
                      const void *buffer, uint32_t length,
                      uint32_t *out_length)
{
    (void)node;
    (void)offset;
    (void)buffer;
    (void)length;
    (void)out_length;

    return -1;
}

static int ext2_truncate(struct vfs_node *node, uint64_t size)
{
    (void)node;
    (void)size;

    return -1;
}

static int ext2_remove(struct vfs_node *node)
{
    (void)node;

    return -1;
}

static int ext2_read(struct vfs_node *node, uint64_t offset, void *buffer,
                     uint32_t length, uint32_t *out_length)
{
    uint64_t flags = smp_spin_lock_irqsave(&ext2_lock);
    int result = ext2_read_locked(node, offset, buffer, length, out_length);

    smp_spin_unlock_irqrestore(&ext2_lock, flags);

    return result;
}

static int ext2_lookup(struct vfs_node *directory, const char *name)
{
    uint64_t flags = smp_spin_lock_irqsave(&ext2_lock);
    int result = ext2_lookup_locked(directory, name);

    smp_spin_unlock_irqrestore(&ext2_lock, flags);

    return result;
}

static int ext2_readdir(struct vfs_node *directory)
{
    uint64_t flags = smp_spin_lock_irqsave(&ext2_lock);
    int result = ext2_readdir_locked(directory);

    smp_spin_unlock_irqrestore(&ext2_lock, flags);

    return result;
}

static const struct vfs_ops ext2_file_ops = {
    ext2_read,
    ext2_write,
    ext2_truncate,
    ext2_remove,
    ext2_lookup,
    ext2_readdir,
    0,
    0,
    0
};

const struct vfs_ops *ext2_ops(void)
{
    return &ext2_file_ops;
}

const struct ext2_stats *ext2_get_stats(void)
{
    return &ext2.stats;
}

int ext2_ready(void)
{
    return ext2.ready;
}

int ext2_probe(void)
{
    uint64_t flags;
    int status;

    if (block_ready() == 0) {
        return 0;
    }

    flags = smp_spin_lock_irqsave(&ext2_lock);
    status = ext2_load_superblock();
    smp_spin_unlock_irqrestore(&ext2_lock, flags);

    if (status == 0) {
        return 1;
    }

    return 0;
}

static int ext2_mount_locked(struct vfs *vfs, const char *mountpoint,
                             int *out_readonly)
{
    struct ext2_node_info *info;
    struct ext2_inode root_inode;
    struct vfs_node *root;
    int status;

    if (vfs == 0 || mountpoint == 0 || ext2.ready != 0) {
        return -1;
    }

    ext2.ready = 0;
    memset(&ext2.stats, 0, sizeof(ext2.stats));

    if (block_ready() == 0) {
        return -1;
    }

    status = ext2_load_superblock();
    if (status != 0) {
        return -1;
    }
    if (ext2_load_group_descriptors() != 0) {
        return -1;
    }
    if (ext2_read_inode(2, &root_inode) != 0) {
        return -1;
    }
    if ((root_inode.mode & EXT2_S_IFMT) != EXT2_S_IFDIR) {
        return -1;
    }

    memset(&ext2_root_node, 0, sizeof(ext2_root_node));
    memset(&ext2_root_info, 0, sizeof(ext2_root_info));
    ext2_root_node.name[0] = '/';
    ext2_root_node.name[1] = '\0';
    ext2_root_node.type = VFS_NODE_DIR;
    ext2_root_node.mode = root_inode.mode & 07777u;
    info = &ext2_root_info;
    info->inode_no = 2;
    info->mode = root_inode.mode;
    info->size = ext2_inode_size(&root_inode);

    root = &ext2_root_node;
    root->private = info;
    root->ops = &ext2_file_ops;
    root->root_node = 1u;
    root->size = info->size;
    ++ext2.stats.nodes_cached;

    if (vfs_mount(vfs, mountpoint, root, "ext2", 0, &ext2_file_ops) != 0) {
        return -1;
    }

    ext2.stats.block_size = ext2.block_size;
    ext2.stats.inodes_count = ext2.inodes_count;
    ext2.stats.groups = ext2.group_count;
    ext2.ready = 1;

    if (out_readonly != 0) {
        *out_readonly = 1;
    }

    return 0;
}

int ext2_mount(struct vfs *vfs, const char *mountpoint, int *out_readonly)
{
    uint64_t flags = smp_spin_lock_irqsave(&ext2_lock);
    int result = ext2_mount_locked(vfs, mountpoint, out_readonly);

    smp_spin_unlock_irqrestore(&ext2_lock, flags);

    return result;
}
