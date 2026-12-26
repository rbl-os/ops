#include "fs_selftest.h"

#include "block.h"
#include "devfs.h"
#include "entropy.h"
#include "ext2.h"
#include "heap.h"
#include "initrd.h"
#include "kobjfs.h"
#include "memutil.h"
#include "pmm.h"
#include "procfs.h"
#include "ramfs.h"
#include "serial.h"
#include "simplefs.h"
#include "smp.h"
#include "sysfs.h"
#include "tarfs.h"
#include "tmpfs.h"
#include "vfs.h"
#include "vfs_internal.h"

#define L5_RAMFS_PATH "/tmp/l5/ramfs.txt"
#define L5_FD_PATH "/tmp/l5/fd.txt"
#define L5_SIMPLEFS_PATH "/mnt/simplefs/rbos012.txt"
#define L5_SIMPLEFS_LARGE_PATH "/mnt/simplefs/rbos015-large.bin"
#define L5_SIMPLEFS_LARGE_BYTES (12u * 1024u)
#define L5_EXT2_PATH "/mnt/ext2/etc/motd"
#define L5_EXT2_NESTED_PATH "/mnt/ext2/usr/share/rbos/data.txt"
#define L5_EXT2_INDIRECT_PATH "/mnt/ext2/var/lib/rbos/indirect.bin"
#define L5_EXT2_INDIRECT_BYTES (32u * 1024u)
#define L5_EXT2_DOUBLE_PATH "/mnt/ext2/var/lib/rbos/double.bin"
#define L5_EXT2_DOUBLE_BYTES (300u * 1024u)
#define L5_EXT2_TRIPLE_PATH "/mnt/ext2/var/lib/rbos/triple.bin"
#define L5_EXT2_TRIPLE_BLOCK_INDEX 65804u
#define L5_EXT2_TRIPLE_BYTES ((L5_EXT2_TRIPLE_BLOCK_INDEX + 1u) * 1024u)
#define L5_EXT2_HOLE_PATH "/mnt/ext2/var/lib/rbos/hole.bin"
#define L5_EXT2_HOLE_BYTES (4u * 1024u)
#define L5_EXT2_HOLE_BLOCK 1u
#define L5_EXT2_BAD_PATH "/mnt/ext2/bad"
#define L5_EXT2_BADREC_PATH "/mnt/ext2/badrec"
#define L5_EXT2_LOOP_PATH "/mnt/ext2/loop"
#define L5_EXT2_LARGE_PATH "/mnt/ext2/large"
#define L5_EXT2_LARGE_CAP EXT2_MAX_DIR_ENTRIES
#define L5_EXT2_SKIP_PATH "/mnt/ext2/skipdir"
#define L5_EXT2_EMPTY_PATH "/mnt/ext2/etc/empty"
#define L5_EXT2_UNICODE_PATH "/mnt/ext2/etc/caf\xc3\xa9.txt"
#define L5_EXT2_BADBLOCK_PATH "/mnt/ext2/badblock.bin"
#define L5_EXT2_BADBLOCK_BYTES 2048u
#define L5_EXT2_LINK_PATH "/mnt/ext2/link"
#define L5_EXT2_FIFO_PATH "/mnt/ext2/fifo"

static const char ramfs_payload[] = "RBOS Layer 5 RAMFS payload\n";
static const char fd_payload[] = "RBOS Layer 5 descriptor write\n";
static const char tarfs_motd[] = "Welcome to Redblue Sovereign OS\n";
static const char simplefs_payload[] =
    "RBOS_L5_SIMPLEFS_PERSISTENT_PAYLOAD\n";
static const char ext2_motd[] = "Redblue Sovereign OS Ext2 read-only mount\n";
static const char ext2_nested[] = "nested ext2 dcache payload\n";

static uint8_t simplefs_large_source[L5_SIMPLEFS_LARGE_BYTES];
static uint8_t simplefs_large_buffer[L5_SIMPLEFS_LARGE_BYTES];
static uint8_t ext2_indirect_buffer[L5_EXT2_INDIRECT_BYTES];
static uint8_t ext2_range_buffer[4096];
static uint8_t tmpfs_large_payload[32768];

/* Layout mirrors fs/tmpfs.c private structures for negative self-tests. */
struct tmpfs_test_block {
    uint64_t index;
    uint8_t *data;
    struct tmpfs_test_block *next;
};

struct tmpfs_test_radix {
    void *slots[64];
};

struct tmpfs_test_inode {
    struct tmpfs_test_radix *root;
};

struct tmpfs_test_state {
    uint64_t max_bytes;
    uint64_t bytes_used;
    uint64_t bytes_peak;
    uint64_t max_inodes;
    uint64_t inodes_used;
    uint64_t physical_blocks;
    uint64_t physical_bytes;
    uint64_t refs;
};

static uint32_t checksum32(const void *data, uint32_t length)
{
    const uint8_t *bytes = (const uint8_t *)data;
    uint32_t hash = 2166136261u;

    for (uint32_t index = 0; index < length; ++index) {
        hash ^= bytes[index];
        hash *= 16777619u;
    }

    return hash;
}

static int fail(const char *stage)
{
    serial_puts("RBOS_L5_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int vfs_path_exists(struct vfs *vfs, const char *path)
{
    struct vfs_node *node = vfs_lookup(vfs, path);

    if (node == 0) {
        return 0;
    }
    vfs_node_release(node);
    return 1;
}

static int test_ramfs(struct vfs *vfs)
{
    uint8_t buffer[128];
    uint32_t length = 0;
    struct vfs_dirent entries[8];
    uint32_t count = 0;
    int fd = -1;
    uint32_t written = 0;

    if (vfs_mkdir_p(vfs, "/tmp/l5", 0755u) != 0) {
        return fail("ramfs_mkdir");
    }
    if (vfs_write_file(vfs, L5_RAMFS_PATH, ramfs_payload,
                       (uint32_t)(sizeof(ramfs_payload) - 1u)) != 0) {
        return fail("ramfs_write");
    }
    if (vfs_read_file(vfs, L5_RAMFS_PATH, buffer, sizeof(buffer), &length) !=
        0) {
        return fail("ramfs_read");
    }
    if (length != sizeof(ramfs_payload) - 1u ||
        memcmp(buffer, ramfs_payload, length) != 0) {
        return fail("ramfs_compare");
    }

    if (vfs_open(vfs, L5_FD_PATH, VFS_O_WRITE, &fd) != 0) {
        return fail("ramfs_open");
    }
    if (vfs_write_fd(vfs, fd, fd_payload,
                     (uint32_t)(sizeof(fd_payload) - 1u), &written) != 0) {
        return fail("ramfs_write_fd");
    }
    if (vfs_close(vfs, fd) != 0) {
        return fail("ramfs_close");
    }

    if (vfs_open(vfs, L5_FD_PATH, VFS_O_READ, &fd) != 0) {
        return fail("ramfs_reopen");
    }
    length = 0;
    if (vfs_read_fd(vfs, fd, buffer, sizeof(buffer), &length) != 0) {
        return fail("ramfs_read_fd");
    }
    if (vfs_close(vfs, fd) != 0) {
        return fail("ramfs_close_read");
    }
    if (length != sizeof(fd_payload) - 1u ||
        memcmp(buffer, fd_payload, length) != 0) {
        return fail("ramfs_fd_compare");
    }

    if (vfs_list(vfs, "/tmp/l5", entries, 8, &count) != 0 || count < 2) {
        return fail("ramfs_list");
    }

    serial_puts("RBOS_L5_RAMFS_OK SIZE=");
    serial_write_hex((uint64_t)(sizeof(ramfs_payload) - 1u));
    serial_puts(" FILES=");
    serial_write_hex(count);
    serial_puts("\n");

    return 0;
}


static int test_tmpfs(struct vfs *vfs)
{
    struct vfs_node *root;
    uint8_t buffer[32];
    uint32_t length = 0;
    uint32_t written = 0;
    int fd = -1;

    root = tmpfs_create_root(8u);
    if (root == 0) {
        return fail("tmpfs_create");
    }
    if (vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("tmpfs_mount");
    }
    vfs_node_release(root);
    if (vfs_write_file(vfs, "/mnt/tmp/data.txt", "abcdef", 6u) != 0) {
        return fail("tmpfs_write");
    }
    if (vfs_open(vfs, "/mnt/tmp/data.txt", VFS_O_RDWR, &fd) != 0) {
        return fail("tmpfs_open");
    }
    if (vfs_seek(vfs, fd, 2u) != 0 ||
        vfs_write_fd(vfs, fd, "XY", 2u, &written) != 0 ||
        written != 2u) {
        return fail("tmpfs_suffix_write");
    }
    if (vfs_seek(vfs, fd, 0u) != 0 || vfs_read_fd(vfs, fd, buffer,
                                                   sizeof(buffer),
                                                   &length) != 0 ||
        length != 6u || memcmp(buffer, "abXYef", 6u) != 0) {
        return fail("tmpfs_suffix_compare");
    }
    serial_puts("RBOS_L5_TMPFS_SUFFIX_OK SIZE=");
    serial_write_hex(length);
    serial_puts("\n");

    written = 99u;
    if (vfs_seek(vfs, fd, 2u) != 0 ||
        vfs_write_fd(vfs, fd, "1234567", 7u, &written) == 0 ||
        written != 0u) {
        return fail("tmpfs_quota_enforce");
    }
    if (vfs_seek(vfs, fd, 0u) != 0 || vfs_read_fd(vfs, fd, buffer,
                                                   sizeof(buffer),
                                                   &length) != 0 ||
        length != 6u || memcmp(buffer, "abXYef", 6u) != 0 ||
        tmpfs_bytes_used(root) != 6u) {
        return fail("tmpfs_quota_atomic");
    }
    if (vfs_seek(vfs, fd, 6u) != 0 ||
        vfs_write_fd(vfs, fd, "GH", 2u, &written) != 0 ||
        written != 2u || tmpfs_bytes_used(root) != 8u) {
        return fail("tmpfs_quota_fill");
    }
    serial_puts("RBOS_L5_TMPFS_QUOTA_OK BYTES=");
    serial_write_hex(tmpfs_bytes_used(root));
    serial_puts(" MAX=8\n");
    if (vfs_close(vfs, fd) != 0) {
        return fail("tmpfs_close");
    }
    fd = -1;

    if (vfs_write_file(vfs, "/mnt/tmp/data.txt", "ab", 2u) != 0 ||
        vfs_open(vfs, "/mnt/tmp/data.txt", VFS_O_RDWR, &fd) != 0 ||
        vfs_seek(vfs, fd, 4u) != 0 ||
        vfs_write_fd(vfs, fd, "Z", 1u, &written) != 0 ||
        written != 1u) {
        return fail("tmpfs_eof_write");
    }
    if (vfs_seek(vfs, fd, 0u) != 0 || vfs_read_fd(vfs, fd, buffer,
                                                   sizeof(buffer),
                                                   &length) != 0 ||
        length != 5u || buffer[0] != 'a' || buffer[1] != 'b' ||
        buffer[2] != 0u || buffer[3] != 0u || buffer[4] != 'Z') {
        return fail("tmpfs_eof_compare");
    }
    serial_puts("RBOS_L5_TMPFS_EOF_OK SIZE=");
    serial_write_hex(length);
    serial_puts("\n");
    if (vfs_close(vfs, fd) != 0) {
        return fail("tmpfs_close_eof");
    }
    fd = -1;

    if (vfs_unlink(vfs, "/mnt/tmp/data.txt") != 0 ||
        tmpfs_bytes_used(root) != 0u) {
        return fail("tmpfs_unlink");
    }
    serial_puts("RBOS_L5_TMPFS_UNLINK_OK BYTES=");
    serial_write_hex(tmpfs_bytes_used(root));
    serial_puts("\n");

    if (vfs_write_file(vfs, "/mnt/tmp/refill.txt", "12345678", 8u) != 0 ||
        tmpfs_bytes_used(root) != 8u) {
        return fail("tmpfs_refill");
    }
    if (vfs_open(vfs, "/mnt/tmp/refill.txt", VFS_O_RDWR, &fd) != 0 ||
        vfs_seek(vfs, fd, 8u) != 0 ||
        vfs_write_fd(vfs, fd, "9", 1u, &written) == 0) {
        return fail("tmpfs_refill_quota");
    }
    if (vfs_close(vfs, fd) != 0) {
        return fail("tmpfs_close_refill");
    }

    serial_puts("RBOS_L5_TMPFS_OK\n");
    return 0;
}

static int test_tmpfs_adversarial(struct vfs *vfs)
{
    struct vfs_node *root;
    struct vfs_node *root_new;
    struct vfs_node *node;
    uint8_t buffer[64];
    uint32_t length = 0;
    uint32_t written = 0;
    uint64_t baseline;
    uint64_t fail_base;
    int fd = -1;
    int fd2 = -1;

    for (uint32_t index = 0; index < sizeof(tmpfs_large_payload); ++index) {
        tmpfs_large_payload[index] = (uint8_t)(index * 13u + 5u);
    }

    root = tmpfs_create_root(4u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_quota_mount");
    }
    vfs_node_release(root);
    if (vfs_write_file(vfs, "/mnt/tmp/a.txt", "abcd", 4u) != 0 ||
        tmpfs_bytes_used(root) != 4u) {
        return fail("adv_quota_seed");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/a.txt", "abcdef", 6u) == 0 ||
        tmpfs_bytes_used(root) != 4u) {
        return fail("adv_quota_grow_reject");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/a.txt", buffer, sizeof(buffer),
                      &length) != 0 ||
        length != 4u || memcmp(buffer, "abcd", 4u) != 0) {
        return fail("adv_quota_preserved");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/b.txt", "xy", 2u) == 0 ||
        tmpfs_bytes_used(root) != 4u ||
        vfs_path_exists(vfs, "/mnt/tmp/b.txt") != 0) {
        return fail("adv_quota_new_reject");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/a.txt", "z", 1u) != 0 ||
        tmpfs_bytes_used(root) != 1u) {
        return fail("adv_quota_shrink");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/a.txt", buffer, sizeof(buffer),
                      &length) != 0 ||
        length != 1u || buffer[0] != 'z') {
        return fail("adv_quota_shrink_preserved");
    }
    if (vfs_unlink(vfs, "/mnt/tmp/a.txt") != 0 ||
        tmpfs_bytes_used(root) != 0u) {
        return fail("adv_quota_unlink");
    }

    root = tmpfs_create_root(8u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/f.txt", "abc", 3u) != 0 ||
        vfs_open(vfs, "/mnt/tmp/f.txt", VFS_O_RDWR, &fd) != 0 ||
        vfs_open(vfs, "/mnt/tmp/f.txt", VFS_O_RDWR, &fd2) != 0) {
        return fail("adv_unlink_setup");
    }
    vfs_node_release(root);
    if (vfs_unlink(vfs, "/mnt/tmp/f.txt") != 0 ||
        vfs_path_exists(vfs, "/mnt/tmp/f.txt") != 0 ||
        tmpfs_bytes_used(root) != 3u) {
        return fail("adv_unlink_retain");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/g.txt", "123456", 6u) == 0 ||
        tmpfs_bytes_used(root) != 3u ||
        vfs_path_exists(vfs, "/mnt/tmp/g.txt") != 0) {
        return fail("adv_unlink_quota_block");
    }
    if (vfs_seek(vfs, fd, 0u) != 0 ||
        vfs_write_fd(vfs, fd, "1234", 4u, &written) != 0 ||
        written != 4u || tmpfs_bytes_used(root) != 4u) {
        return fail("adv_unlink_detached_grow");
    }
    if (vfs_write_fd(vfs, fd2, "123456789", 9u, &written) == 0 ||
        tmpfs_bytes_used(root) != 4u) {
        return fail("adv_unlink_detached_quota");
    }
    if (vfs_close(vfs, fd) != 0) {
        return fail("adv_unlink_close_one");
    }
    fd = -1;
    if (tmpfs_bytes_used(root) != 4u) {
        return fail("adv_unlink_quota_until_last");
    }
    if (vfs_close(vfs, fd2) != 0) {
        return fail("adv_unlink_close_two");
    }
    fd2 = -1;
    if (tmpfs_bytes_used(root) != 0u) {
        return fail("adv_unlink_release_last");
    }

    root = tmpfs_create_root(128u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/f.txt", "old", 3u) != 0 ||
        vfs_open(vfs, "/mnt/tmp/f.txt", VFS_O_RDWR, &fd) != 0) {
        return fail("adv_fd_setup");
    }
    vfs_node_release(root);
    if (vfs_unlink(vfs, "/mnt/tmp/f.txt") != 0 ||
        vfs_mkdir(vfs, "/mnt/tmp/f.txt", 0755u) != 0) {
        return fail("adv_fd_recreate_dir");
    }
    if (vfs_write_fd(vfs, fd, "X", 1u, &written) != 0 ||
        written != 1u || vfs_seek(vfs, fd, 0u) != 0) {
        return fail("adv_fd_write_bound");
    }
    length = 0;
    if (vfs_read_fd(vfs, fd, buffer, sizeof(buffer), &length) != 0 ||
        length != 3u || memcmp(buffer, "Xld", 3u) != 0) {
        return fail("adv_fd_read_bound");
    }
    if (vfs_read_file(vfs, "/mnt/tmp/f.txt", buffer, sizeof(buffer),
                      &length) == 0) {
        return fail("adv_fd_recreated_dir");
    }
    if (vfs_close(vfs, fd) != 0) {
        return fail("adv_fd_close_bound");
    }
    fd = -1;
    if (tmpfs_bytes_used(root) != 0u) {
        return fail("adv_fd_quota_release");
    }
    if (vfs_unlink(vfs, "/mnt/tmp/f.txt") != 0) {
        return fail("adv_fd_dir_cleanup");
    }

    root = tmpfs_create_root(64u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/file.txt", "first", 5u) != 0 ||
        vfs_open(vfs, "/mnt/tmp/file.txt", VFS_O_RDWR, &fd) != 0) {
        return fail("adv_remount_setup");
    }
    vfs_node_release(root);
    root_new = tmpfs_create_root(64u);
    if (root_new == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root_new, "tmpfs", 1,
                  tmpfs_ops()) != 0) {
        return fail("adv_remount_replace");
    }
    vfs_node_release(root_new);
    if (vfs_path_exists(vfs, "/mnt/tmp/file.txt") != 0) {
        return fail("adv_remount_empty");
    }
    length = 0;
    if (vfs_read_fd(vfs, fd, buffer, sizeof(buffer), &length) != 0 ||
        length != 5u || memcmp(buffer, "first", 5u) != 0) {
        return fail("adv_remount_fd_read");
    }
    if (vfs_seek(vfs, fd, 5u) != 0 ||
        vfs_write_fd(vfs, fd, "-tail", 5u, &written) != 0 ||
        written != 5u || vfs_seek(vfs, fd, 0u) != 0) {
        return fail("adv_remount_fd_write");
    }
    length = 0;
    if (vfs_read_fd(vfs, fd, buffer, sizeof(buffer), &length) != 0 ||
        length != 10u || memcmp(buffer, "first-tail", 10u) != 0) {
        return fail("adv_remount_fd_data");
    }
    if (vfs_path_exists(vfs, "/mnt/tmp/file.txt") != 0 ||
        tmpfs_bytes_used(root_new) != 0u ||
        vfs_close(vfs, fd) != 0) {
        return fail("adv_remount_isolated");
    }
    fd = -1;

    root = tmpfs_create_root(16u * 1024u * 1024u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_sparse_setup");
    }
    vfs_node_release(root);
    baseline = heap_used_bytes();
    if (vfs_write_file(vfs, "/mnt/tmp/sparse.txt", "abcd", 4u) != 0 ||
        vfs_open(vfs, "/mnt/tmp/sparse.txt", VFS_O_RDWR, &fd) != 0) {
        return fail("adv_sparse_seed");
    }
    if (vfs_seek(vfs, fd, 8u * 1024u * 1024u) != 0 ||
        vfs_write_fd(vfs, fd, "x", 1u, &written) != 0 ||
        written != 1u ||
        tmpfs_bytes_used(root) != (8u * 1024u * 1024u + 1u) ||
        heap_used_bytes() > baseline + 2u * 1024u * 1024u) {
        return fail("adv_sparse_bounded");
    }
    if (vfs_seek(vfs, fd, 0u) != 0 ||
        vfs_read_fd(vfs, fd, buffer, 4u, &length) != 0 ||
        length != 4u || memcmp(buffer, "abcd", 4u) != 0) {
        return fail("adv_sparse_head");
    }
    if (vfs_seek(vfs, fd, 8u * 1024u * 1024u - 2u) != 0) {
        return fail("adv_sparse_seek_tail");
    }
    length = 0;
    if (vfs_read_fd(vfs, fd, buffer, 4u, &length) != 0 ||
        length != 3u || buffer[0] != 0u || buffer[1] != 0u ||
        buffer[2] != 'x') {
        return fail("adv_sparse_tail");
    }
    if (vfs_seek(vfs, fd, VFS_MAX_FILE_BYTES) != 0 ||
        vfs_write_fd(vfs, fd, "y", 1u, &written) == 0 ||
        tmpfs_bytes_used(root) != (8u * 1024u * 1024u + 1u) ||
        vfs_close(vfs, fd) != 0 ||
        vfs_unlink(vfs, "/mnt/tmp/sparse.txt") != 0 ||
        tmpfs_bytes_used(root) != 0u ||
        heap_used_bytes() != baseline) {
        return fail("adv_sparse_reclaim");
    }
    fd = -1;

    root = tmpfs_create_root(131072u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_reclaim_mount");
    }
    vfs_node_release(root);
    baseline = heap_used_bytes();
    for (uint32_t cycle = 0; cycle < 8u; ++cycle) {
        if (vfs_write_file(vfs, "/mnt/tmp/churn.bin",
                           tmpfs_large_payload, 4096u) != 0 ||
            vfs_write_file(vfs, "/mnt/tmp/churn.bin",
                           tmpfs_large_payload, 16384u) != 0 ||
            vfs_write_file(vfs, "/mnt/tmp/churn.bin",
                           tmpfs_large_payload, 8192u) != 0 ||
            tmpfs_bytes_used(root) != 8192u ||
            vfs_unlink(vfs, "/mnt/tmp/churn.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u) {
            return fail("adv_reclaim_churn");
        }
        if (heap_used_bytes() != baseline) {
            return fail("adv_reclaim_heap");
        }
    }
    if (vfs_write_file(vfs, "/mnt/tmp/trunc.bin",
                       tmpfs_large_payload, 4096u) != 0) {
        return fail("adv_truncate_seed");
    }
    node = vfs_lookup(vfs, "/mnt/tmp/trunc.bin");
    if (node == 0 || node->ops == 0 || node->ops->truncate == 0 ||
        node->ops->truncate(node, 16384u) != 0 ||
        tmpfs_bytes_used(root) != 16384u ||
        node->ops->truncate(node, 32768u) != 0 ||
        tmpfs_bytes_used(root) != 32768u ||
        node->ops->truncate(node, 8192u) != 0 ||
        tmpfs_bytes_used(root) != 8192u ||
        node->ops->truncate(node, 0u) != 0 ||
        tmpfs_bytes_used(root) != 0u) {
        return fail("adv_truncate_reclaim");
    }
    vfs_node_release(node);
    if (vfs_unlink(vfs, "/mnt/tmp/trunc.bin") != 0 ||
        heap_used_bytes() != baseline) {
        return fail("adv_truncate_unlink");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/fail.bin", "abcd", 4u) != 0) {
        return fail("adv_alloc_fail_seed");
    }
    node = vfs_lookup(vfs, "/mnt/tmp/fail.bin");
    if (node == 0) {
        return fail("adv_alloc_fail_lookup");
    }
    fail_base = heap_used_bytes();
    written = 0;
    if (vfs_node_write_data(node, 8u * 1024u * 1024u, "x", 1u,
                            &written) == 0 ||
        written != 0u || node->size != 4u ||
        heap_used_bytes() != fail_base) {
        return fail("adv_alloc_fail_atomic");
    }
    vfs_node_release(node);
    if (vfs_unlink(vfs, "/mnt/tmp/fail.bin") != 0 ||
        heap_used_bytes() != baseline) {
        return fail("adv_alloc_fail_reclaim");
    }

    root = tmpfs_create_root(65536u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/big.bin", tmpfs_large_payload,
                       16384u) != 0) {
        return fail("adv_mount_free_setup");
    }
    vfs_node_release(root);
    root_new = tmpfs_create_root(65536u);
    if (root_new == 0) {
        return fail("adv_mount_free_new");
    }
    baseline = heap_used_bytes();
    if (vfs_mount(vfs, "/mnt/tmp", root_new, "tmpfs", 1,
                  tmpfs_ops()) != 0) {
        return fail("adv_mount_free_replace");
    }
    vfs_node_release(root_new);
    fail_base = heap_used_bytes();
    if (baseline <= fail_base || baseline - fail_base < 16384u ||
        vfs_path_exists(vfs, "/mnt/tmp/big.bin") != 0) {
        return fail("adv_mount_free_reclaim");
    }

    root = tmpfs_create_root_with_limits(65536u, 8u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_inode_files_setup");
    }
    vfs_node_release(root);
    baseline = heap_used_bytes();
    {
        char path[16];

        memcpy(path, "/mnt/tmp/f0", 12u);
        for (uint32_t index = 0; index < 7u; ++index) {
            uint8_t byte = (uint8_t)('a' + index);

            path[10] = (char)('a' + index);
            if (vfs_write_file(vfs, path, &byte, 1u) != 0 ||
                tmpfs_bytes_used(root) != (uint64_t)(index + 1u) ||
                tmpfs_inodes_used(root) != (uint64_t)(index + 2u) ||
                heap_used_bytes() >
                    baseline + (size_t)(index + 1u) * 16384u) {
                return fail("adv_inode_byte_files");
            }
            length = 0;
            buffer[0] = 0;
            if (vfs_read_file(vfs, path, buffer, 1u, &length) != 0 ||
                length != 1u || buffer[0] != byte) {
                return fail("adv_inode_byte_read");
            }
        }
        path[10] = 'h';
        if (vfs_write_file(vfs, path, "x", 1u) == 0 ||
            tmpfs_bytes_used(root) != 7u ||
            tmpfs_inodes_used(root) != 8u ||
            vfs_path_exists(vfs, path) != 0) {
            return fail("adv_inode_cap");
        }
        for (uint32_t index = 0; index < 7u; ++index) {
            path[10] = (char)('a' + index);
            if (vfs_unlink(vfs, path) != 0) {
                return fail("adv_inode_unlink");
            }
        }
        if (tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u ||
            heap_used_bytes() != baseline) {
            return fail("adv_inode_reclaim");
        }
    }

    root = tmpfs_create_root_with_limits(65536u, 8u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_sparse_trunc_setup");
    }
    vfs_node_release(root);
    fail_base = heap_used_bytes();
    if (vfs_create(vfs, "/mnt/tmp/sparse.bin", 0644u) != 0) {
        return fail("adv_sparse_trunc_create");
    }
    node = vfs_lookup(vfs, "/mnt/tmp/sparse.bin");
    if (node == 0 || node->ops == 0 || node->ops->truncate == 0 ||
        node->ops->read == 0) {
        return fail("adv_sparse_trunc_lookup");
    }
    baseline = heap_used_bytes();
    if (node->ops->truncate(node, 49152u) != 0 ||
        node->size != 49152u || tmpfs_bytes_used(root) != 49152u ||
        heap_used_bytes() != baseline) {
        return fail("adv_sparse_trunc_grow");
    }
    if (node->ops->truncate(node, 73728u) == 0 ||
        node->size != 49152u || tmpfs_bytes_used(root) != 49152u ||
        heap_used_bytes() != baseline) {
        return fail("adv_sparse_trunc_quota");
    }
    memset(buffer, 0xAAu, 1u);
    length = 0;
    if (node->ops->read(node, 40000u, buffer, 1u, &length) != 0 ||
        length != 1u || buffer[0] != 0u ||
        heap_used_bytes() != baseline) {
        return fail("adv_sparse_trunc_read");
    }
    if (node->ops->truncate(node, 4096u) != 0 ||
        node->size != 4096u || tmpfs_bytes_used(root) != 4096u) {
        return fail("adv_sparse_trunc_shrink");
    }
    if (node->ops->truncate(node, 0u) != 0 ||
        node->size != 0u || tmpfs_bytes_used(root) != 0u) {
        return fail("adv_sparse_trunc_zero");
    }
    vfs_node_release(node);
    if (vfs_unlink(vfs, "/mnt/tmp/sparse.bin") != 0 ||
        tmpfs_bytes_used(root) != 0u ||
        tmpfs_inodes_used(root) != 1u ||
        heap_used_bytes() != fail_base) {
        return fail("adv_sparse_trunc_reclaim");
    }

    root = tmpfs_create_root_with_limits(524288u, 8u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_append_setup");
    }
    vfs_node_release(root);
    baseline = heap_used_bytes();
    if (vfs_write_file(vfs, "/mnt/tmp/append.bin", "A", 1u) != 0 ||
        vfs_open(vfs, "/mnt/tmp/append.bin", VFS_O_WRITE_APPEND,
                 &fd) != 0) {
        return fail("adv_append_open");
    }
    for (uint32_t index = 0; index < 64u; ++index) {
        written = 0;
        if (vfs_write_fd(vfs, fd, tmpfs_large_payload, 4096u,
                         &written) != 0 ||
            written != 4096u) {
            return fail("adv_append_write");
        }
    }
    if (vfs_close(vfs, fd) != 0) {
        return fail("adv_append_close");
    }
    fd = -1;
    {
        uint64_t expected = 1u + (uint64_t)64u * 4096u;

        node = vfs_lookup(vfs, "/mnt/tmp/append.bin");
        if (tmpfs_bytes_used(root) != expected || node == 0 ||
            node->size != expected ||
            heap_used_bytes() > baseline + 1024u * 1024u) {
            return fail("adv_append_bounds");
        }
        vfs_node_release(node);
        if (vfs_open(vfs, "/mnt/tmp/append.bin", VFS_O_READ,
                     &fd) != 0 ||
            vfs_seek(vfs, fd, 0u) != 0 ||
            vfs_read_fd(vfs, fd, buffer, 1u, &length) != 0 ||
            length != 1u || buffer[0] != 'A') {
            return fail("adv_append_head");
        }
        length = 0;
        if (vfs_seek(vfs, fd, expected - 1u) != 0 ||
            vfs_read_fd(vfs, fd, buffer, 1u, &length) != 0 ||
            length != 1u || buffer[0] != tmpfs_large_payload[4095]) {
            return fail("adv_append_tail");
        }
        if (vfs_close(vfs, fd) != 0) {
            return fail("adv_append_close_read");
        }
        fd = -1;
        if (vfs_unlink(vfs, "/mnt/tmp/append.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u ||
            heap_used_bytes() != baseline) {
            return fail("adv_append_reclaim");
        }
    }

    {
        struct vfs_node *file_node;
        struct vfs_node *dir_node;
        enum vfs_node_type saved_type;

        root = tmpfs_create_root(4096u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/tmp/safety.bin", "ab", 2u) != 0) {
            return fail("adv_type_setup");
        }
        vfs_node_release(root);
        file_node = vfs_lookup(vfs, "/mnt/tmp/safety.bin");
        dir_node = vfs_lookup(vfs, "/mnt/tmp");
        if (file_node == 0 || file_node->ops == 0 ||
            dir_node == 0 || dir_node->ops == 0 ||
            dir_node->ops->write == 0) {
            return fail("adv_type_lookup");
        }
        written = 0xFFFFFFFFu;
        if (dir_node->ops->write(dir_node, 0u, 0, 0u, &written) == 0 ||
            written != 0u) {
            return fail("adv_zero_dir_write");
        }
        written = 0xFFFFFFFFu;
        if (file_node->ops->write(file_node,
                                  TMPFS_MAX_BYTES_LIMIT + 1u, 0, 0u,
                                  &written) == 0 ||
            written != 0u) {
            return fail("adv_zero_offset_write");
        }
        written = 0xFFFFFFFFu;
        if (file_node->ops->write(file_node, 0u, 0, 0u, &written) != 0 ||
            written != 0u) {
            return fail("adv_zero_valid_write");
        }
        node = file_node;
        fail_base = node->fs_accounted_size;
        node->fs_accounted_size = fail_base + 1u;
        written = 0xFFFFFFFFu;
        if (node->ops->write(node, 0u, 0, 0u, &written) == 0 ||
            written != 0u) {
            return fail("adv_zero_badstate_write");
        }
        node->fs_accounted_size = fail_base;
        saved_type = node->type;
        node->type = VFS_NODE_DEV;
        memset(buffer, 0xAAu, sizeof(buffer));
        length = 0xFFFFFFFFu;
        if (node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            length != 0u || buffer[0] != 0xAAu) {
            return fail("adv_dev_read_reject");
        }
        written = 0xFFFFFFFFu;
        if (node->ops->write(node, 0u, "x", 1u, &written) == 0 ||
            node->ops->write(node, 0u, 0, 0u, &written) == 0 ||
            node->ops->truncate(node, 0u) == 0) {
            return fail("adv_dev_ops_reject");
        }
        node->type = saved_type;
        length = 0;
        if (vfs_read_file(vfs, "/mnt/tmp/safety.bin", buffer,
                          sizeof(buffer), &length) != 0 ||
            length != 2u || memcmp(buffer, "ab", 2u) != 0) {
            return fail("adv_dev_restore_file");
        }
        vfs_node_release(file_node);
        vfs_node_release(dir_node);
        if (vfs_unlink(vfs, "/mnt/tmp/safety.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u) {
            return fail("adv_type_cleanup");
        }
    }

    {
        struct vfs_node *fake_dir =
            vfs_node_create("reldir", VFS_NODE_DIR, 0755u);
        struct vfs_node *fake_dev =
            vfs_node_create("reldev", VFS_NODE_DEV, 0600u);
        uint64_t marker[4] = {
            0x1122334455667788ULL, 0x99AABBCCDDEEFF00ULL,
            0x0F1E2D3C4B5A6978ULL, 0x8877665544332211ULL
        };

        if (fake_dir == 0 || fake_dev == 0) {
            return fail("adv_release_type_alloc");
        }
        fake_dir->private = (void *)marker;
        fake_dev->private = (void *)marker;
        tmpfs_ops()->release(fake_dir);
        tmpfs_ops()->release(fake_dev);
        if (fake_dir->private != (void *)marker ||
            fake_dev->private != (void *)marker ||
            marker[0] != 0x1122334455667788ULL ||
            marker[3] != 0x8877665544332211ULL) {
            return fail("adv_release_type_guard");
        }
        vfs_node_release(fake_dir);
        vfs_node_release(fake_dev);
    }

    {
        root = tmpfs_create_root(64u);
        if (root == 0) {
            return fail("adv_ref_alloc");
        }
        for (uint32_t index = 0; index < 32u; ++index) {
            vfs_node_retain(root);
        }
        for (uint32_t index = 0; index < 32u; ++index) {
            vfs_node_release(root);
        }
        if (root->refs != 1u || tmpfs_bytes_used(root) != 0u) {
            return fail("adv_ref_balance");
        }
        vfs_node_release(root);
    }

    root = tmpfs_create_root_with_limits(4096u, 8u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_multi_block_setup");
    }
    vfs_node_release(root);
    fail_base = heap_used_bytes();
    if (vfs_write_file(vfs, "/mnt/tmp/multi.bin", "ab", 2u) != 0) {
        return fail("adv_multi_block_seed");
    }
    node = vfs_lookup(vfs, "/mnt/tmp/multi.bin");
    if (node == 0) {
        return fail("adv_multi_block_lookup");
    }
    baseline = heap_used_bytes();
    written = 0;
    if (node->ops->write(node, 0u, tmpfs_large_payload, 4097u,
                         &written) == 0 ||
        written != 0u || node->size != 2u ||
        tmpfs_bytes_used(root) != 2u ||
        heap_used_bytes() != baseline) {
        return fail("adv_multi_block_atomic");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/multi.bin", buffer,
                      sizeof(buffer), &length) != 0 ||
        length != 2u || memcmp(buffer, "ab", 2u) != 0) {
        return fail("adv_multi_block_preserved");
    }
    vfs_node_release(node);
    if (vfs_unlink(vfs, "/mnt/tmp/multi.bin") != 0 ||
        tmpfs_bytes_used(root) != 0u ||
        tmpfs_inodes_used(root) != 1u ||
        heap_used_bytes() != fail_base) {
        return fail("adv_multi_block_reclaim");
    }

    if (TMPFS_DEFAULT_MAX_BYTES != 1048576u ||
        TMPFS_DEFAULT_MAX_INODES != 256u ||
        TMPFS_MAX_BYTES_LIMIT != 1073741824ULL ||
        TMPFS_MAX_INODES_LIMIT != 1024ULL) {
        return fail("adv_limit_parity");
    }
    serial_puts("RBOS_L5_TMPFS_LIMIT_PARITY_OK\n");
    root = tmpfs_create_root_with_limits(TMPFS_MAX_BYTES_LIMIT,
                                         TMPFS_MAX_INODES_LIMIT);
    if (root == 0 ||
        tmpfs_max_bytes(root) != TMPFS_MAX_BYTES_LIMIT ||
        tmpfs_max_inodes(root) != TMPFS_MAX_INODES_LIMIT) {
        return fail("adv_limit_max_accept");
    }
    vfs_node_release(root);

    {
        struct vfs_node *dir_node;
        struct vfs_node *zero_file;

        root = tmpfs_create_root(4096u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1,
                      tmpfs_ops()) != 0) {
            return fail("adv_remove_setup");
        }
        vfs_node_release(root);
        if (tmpfs_ops()->remove(0) == 0 ||
            tmpfs_ops()->remove(root) == 0) {
            return fail("adv_remove_null_root");
        }
        if (vfs_mkdir(vfs, "/mnt/tmp/empty", 0755u) != 0 ||
            vfs_mkdir(vfs, "/mnt/tmp/full", 0755u) != 0 ||
            vfs_write_file(vfs, "/mnt/tmp/full/child", "y", 1u) != 0 ||
            vfs_create(vfs, "/mnt/tmp/zero", 0644u) != 0) {
            return fail("adv_remove_seed");
        }
        dir_node = vfs_lookup(vfs, "/mnt/tmp/empty");
        zero_file = vfs_lookup(vfs, "/mnt/tmp/zero");
        if (dir_node == 0 || zero_file == 0 ||
            tmpfs_ops()->remove(dir_node) != 0 ||
            tmpfs_ops()->remove(zero_file) != 0) {
            return fail("adv_remove_valid");
        }
        vfs_node_release(dir_node);
        dir_node = vfs_lookup(vfs, "/mnt/tmp/full");
        if (dir_node == 0 || tmpfs_ops()->remove(dir_node) == 0) {
            return fail("adv_remove_nonempty_dir");
        }
        vfs_node_release(dir_node);
        zero_file->fs_accounted_size = 1u;
        if (tmpfs_ops()->remove(zero_file) == 0) {
            return fail("adv_remove_bad_accounting");
        }
        zero_file->fs_accounted_size = 0u;
        zero_file->type = VFS_NODE_DEV;
        if (tmpfs_ops()->remove(zero_file) != 0) {
            return fail("adv_remove_dev");
        }
        zero_file->private = (void *)1;
        if (tmpfs_ops()->remove(zero_file) == 0) {
            return fail("adv_remove_dev_private");
        }
        zero_file->private = 0;
        zero_file->type = 99;
        if (tmpfs_ops()->remove(zero_file) == 0) {
            return fail("adv_remove_bad_type");
        }
        zero_file->type = VFS_NODE_FILE;
        vfs_node_release(zero_file);
        if (vfs_unlink(vfs, "/mnt/tmp/empty") != 0 ||
            vfs_unlink(vfs, "/mnt/tmp/full/child") != 0 ||
            vfs_unlink(vfs, "/mnt/tmp/full") != 0 ||
            vfs_unlink(vfs, "/mnt/tmp/zero") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u) {
            return fail("adv_remove_cleanup");
        }
    }

    {
        uint64_t marker[4] = {
            0x1122334455667788ULL, 0x99AABBCCDDEEFF00ULL,
            0x0F1E2D3C4B5A6978ULL, 0x8877665544332211ULL
        };
        struct vfs_node *fake_file;

        root = tmpfs_create_root(4096u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/tmp/keep", "abcd", 4u) != 0) {
            return fail("adv_release_corrupt_setup");
        }
        vfs_node_release(root);
        tmpfs_ops()->retain(root);
        fake_file = vfs_node_create("fakefile", VFS_NODE_FILE, 0644u);
        if (fake_file == 0) {
            return fail("adv_release_corrupt_alloc");
        }
        fake_file->ops = tmpfs_ops();
        fake_file->fs_data = root->fs_data;
        fake_file->size = 5u;
        fake_file->fs_accounted_size = 5u;
        fake_file->private = (void *)marker;
        vfs_node_release(fake_file);
        if (tmpfs_bytes_used(root) != 4u ||
            marker[0] != 0x1122334455667788ULL ||
            marker[3] != 0x8877665544332211ULL) {
            return fail("adv_release_corrupt_accounting");
        }
        length = 0;
        if (vfs_read_file(vfs, "/mnt/tmp/keep", buffer, sizeof(buffer),
                          &length) != 0 ||
            length != 4u || memcmp(buffer, "abcd", 4u) != 0 ||
            vfs_unlink(vfs, "/mnt/tmp/keep") != 0 ||
            tmpfs_bytes_used(root) != 0u) {
            return fail("adv_release_corrupt_cleanup");
        }
    }

    {
        uint64_t marker[4] = {
            0x0123456789ABCDEFULL, 0xFEDCBA9876543210ULL,
            0x55AA55AA55AA55AAULL, 0xA5A5A5A5A5A5A5A5ULL
        };
        uint64_t *fake_state;
        struct vfs_node *fake_file;

        root = tmpfs_create_root(4096u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1,
                      tmpfs_ops()) != 0) {
            return fail("adv_release_corrupt_state_setup");
        }
        vfs_node_release(root);
        fake_state = (uint64_t *)kzalloc(8u * sizeof(uint64_t));
        if (fake_state == 0) {
            return fail("adv_release_corrupt_state_alloc");
        }
        /* max_bytes=0 makes tmpfs_state_sane() fail; refs=1 at offset 7. */
        fake_state[7] = 1u;
        fake_file = vfs_node_create("corruptfile", VFS_NODE_FILE, 0644u);
        if (fake_file == 0) {
            return fail("adv_release_corrupt_state_file");
        }
        fake_file->ops = tmpfs_ops();
        fake_file->fs_data = fake_state;
        fake_file->size = 5u;
        fake_file->fs_accounted_size = 5u;
        fake_file->fs_quota_counted = 1u;
        fake_file->private = (void *)marker;
        vfs_node_release(fake_file);
        if (marker[0] != 0x0123456789ABCDEFULL ||
            marker[1] != 0xFEDCBA9876543210ULL ||
            marker[2] != 0x55AA55AA55AA55AAULL ||
            marker[3] != 0xA5A5A5A5A5A5A5A5ULL ||
            tmpfs_bytes_used(root) != 0u) {
            return fail("adv_release_corrupt_state_fail_closed");
        }
    }

    {
        root = tmpfs_create_root(16u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1,
                      tmpfs_ops()) != 0) {
            return fail("adv_dev_release_setup");
        }
        vfs_node_release(root);
        fail_base = heap_used_bytes();
        if (vfs_create(vfs, "/mnt/tmp/devq", 0644u) != 0) {
            return fail("adv_dev_release_create");
        }
        node = vfs_lookup(vfs, "/mnt/tmp/devq");
        if (node == 0 || node->ops == 0 || node->ops->truncate == 0) {
            return fail("adv_dev_release_lookup");
        }
        baseline = heap_used_bytes();
        if (node->ops->truncate(node, 8u) != 0 ||
            node->size != 8u || tmpfs_bytes_used(root) != 8u ||
            heap_used_bytes() != baseline) {
            return fail("adv_dev_release_sparse");
        }
        node->type = VFS_NODE_DEV;
        vfs_node_release(node);
        if (vfs_unlink(vfs, "/mnt/tmp/devq") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u ||
            heap_used_bytes() != fail_base) {
            return fail("adv_dev_release_reclaim");
        }
    }

    {
        uint32_t chunks = 0;
        uint32_t failed = 0;

        root = tmpfs_create_root(TMPFS_MAX_BYTES_LIMIT);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1,
                      tmpfs_ops()) != 0) {
            return fail("adv_physical_cap_setup");
        }
        vfs_node_release(root);
        baseline = heap_used_bytes();
        if (vfs_create(vfs, "/mnt/tmp/cap.bin", 0644u) != 0) {
            return fail("adv_physical_cap_create");
        }
        node = vfs_lookup(vfs, "/mnt/tmp/cap.bin");
        if (node == 0 || node->ops == 0 || node->ops->write == 0) {
            return fail("adv_physical_cap_lookup");
        }
        for (uint32_t index = 0; index < 128u; ++index) {
            uint64_t before_bytes = tmpfs_bytes_used(root);
            uint64_t before_heap = heap_used_bytes();

            written = 0xFFFFFFFFu;
            if (node->ops->write(node, (uint64_t)index * 32768u,
                                 tmpfs_large_payload, 32768u,
                                 &written) == 0) {
                if (written != 32768u ||
                    node->size != (uint64_t)(index + 1u) * 32768u ||
                    tmpfs_bytes_used(root) != node->size) {
                    return fail("adv_physical_cap_grow");
                }
                chunks = index + 1u;
            } else {
                if (written != 0u ||
                    node->size != before_bytes ||
                    tmpfs_bytes_used(root) != before_bytes ||
                    heap_used_bytes() != before_heap) {
                    return fail("adv_physical_cap_atomic");
                }
                failed = 1u;
                break;
            }
        }
        vfs_node_release(node);
        if (failed == 0u || chunks == 0u ||
            vfs_unlink(vfs, "/mnt/tmp/cap.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u ||
            heap_used_bytes() != baseline) {
            return fail("adv_physical_cap_reclaim");
        }
    }

    serial_puts("RBOS_L5_TMPFS_ADVERSARIAL_OK\n");
    return 0;
}

static int test_vfs_paths(struct vfs *vfs)
{
    struct vfs_node *root;
    char out[VFS_PATH_MAX];
    char parent[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    char name63[65];
    char name64[65];
    char path_buf[VFS_PATH_MAX + 32];
    char too_long[320];
    char deep[80];
    uint8_t buffer[8];
    uint32_t length = 0;

    for (uint32_t index = 0; index < 63u; ++index) {
        name63[index] = 'a';
    }
    name63[63] = '\0';
    for (uint32_t index = 0; index < 64u; ++index) {
        name64[index] = 'a';
    }
    name64[64] = '\0';

    if (vfs_normalize_path(0, out) == 0 ||
        vfs_normalize_path("", out) == 0 ||
        vfs_normalize_path("/a\nb", out) == 0 ||
        vfs_normalize_path("/a\tb", out) == 0 ||
        vfs_normalize_path("/a\x7f" "b", out) == 0) {
        return fail("adv_path_controls");
    }
    if (vfs_node_create(name64, VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("bad\nname", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("bad\x7f" "name", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("bad/name", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create(".", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("..", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("/", VFS_NODE_DIR, 0755u) != 0) {
        return fail("adv_name_validate");
    }

    root = tmpfs_create_root(1024u);
    if (root == 0) {
        return fail("adv_root_path_alloc");
    }
    if (vfs_mount(vfs, "/", root, "tmpfs", 1, tmpfs_ops()) == 0 ||
        vfs_mount(vfs, "", root, "tmpfs", 1, tmpfs_ops()) == 0 ||
        vfs_mounted(vfs, "/") != 0) {
        vfs_node_release(root);
        return fail("adv_mount_root_reject");
    }
    vfs_node_release(root);
    if (vfs_path_exists(vfs, "/") == 0) {
        return fail("adv_root_lookup_preserved");
    }

    root = tmpfs_create_root(4096u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_path_mount");
    }
    vfs_node_release(root);
    memcpy(path_buf, "/mnt/tmp/", 9u);
    memcpy(path_buf + 9u, name63, 64u);
    if (vfs_write_file(vfs, path_buf, "ok", 2u) != 0) {
        return fail("adv_name_max_valid");
    }
    memcpy(path_buf + 9u, name64, 65u);
    if (vfs_write_file(vfs, path_buf, "no", 2u) == 0 ||
        vfs_path_exists(vfs, path_buf) != 0 ||
        vfs_mkdir(vfs, path_buf, 0755u) == 0) {
        return fail("adv_name_overlong_reject");
    }
    memcpy(path_buf + 9u, name63, 64u);
    length = 0;
    if (vfs_read_file(vfs, path_buf, buffer, sizeof(buffer), &length) != 0 ||
        length != 2u || memcmp(buffer, "ok", 2u) != 0) {
        return fail("adv_name_no_alias");
    }

    for (size_t index = 0; index < 300u; ++index) {
        too_long[index] = (index % 17u == 0u) ? '/' : 'a';
    }
    too_long[300] = '\0';
    if (vfs_normalize_path(too_long, out) == 0 ||
        vfs_path_exists(vfs, too_long) != 0 ||
        vfs_write_file(vfs, too_long, "x", 1u) == 0) {
        return fail("adv_path_overlong");
    }
    for (uint32_t index = 0; index < 33u; ++index) {
        deep[index * 2u] = '/';
        deep[index * 2u + 1u] = 'd';
    }
    deep[66] = '\0';
    if (vfs_normalize_path(deep, out) == 0 ||
        vfs_mkdir_p(vfs, deep, 0755u) == 0) {
        return fail("adv_path_overdeep");
    }
    if (vfs_path_exists(vfs, 0) != 0 ||
        vfs_path_exists(vfs, "") != 0 ||
        vfs_write_file(vfs, 0, "x", 1u) == 0 ||
        vfs_mkdir(vfs, 0, 0755u) == 0) {
        return fail("adv_path_nil_empty");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/a\nb", "x", 1u) == 0 ||
        vfs_mkdir(vfs, "/mnt/tmp/a\tb", 0755u) == 0 ||
        vfs_path_exists(vfs, "/mnt/tmp/a\nb") != 0) {
        return fail("adv_path_control_ops");
    }
    if (vfs_normalize_path("/../a", out) == 0 ||
        vfs_normalize_path("/../../etc/passwd", out) == 0 ||
        vfs_normalize_path("/mnt/tmp/../../../etc", out) == 0 ||
        vfs_normalize_path("a/../../b", out) == 0 ||
        vfs_normalize_path_len("/../a", 5u, out) == 0 ||
        vfs_path_split("/../a", parent, name) == 0 ||
        vfs_path_split("../../etc/passwd", parent, name) == 0 ||
        vfs_path_exists(vfs, "/../a") != 0 ||
        vfs_path_exists(vfs, "../../etc/passwd") != 0 ||
        vfs_write_file(vfs, "/../a", "x", 1u) == 0 ||
        vfs_mkdir(vfs, "/../../etc", 0755u) == 0) {
        return fail("adv_path_dotdot_reject");
    }
    if (vfs_normalize_path("/foo/bar/../baz", out) != 0 ||
        vfs_streq(out, "/foo/baz") == 0 ||
        vfs_path_split("/foo/bar/../baz", parent, name) != 0 ||
        vfs_streq(parent, "/foo") == 0 || vfs_streq(name, "baz") == 0) {
        return fail("adv_path_dotdot_inner");
    }

    serial_puts("RBOS_L5_VFS_PATHS_OK\n");
    return 0;
}

static int test_vfs_mount_replacement(struct vfs *vfs)
{
    struct vfs_node *root_a;
    struct vfs_node *root_b;
    struct vfs_node *root_c;
    struct vfs_node *root_b2;
    struct vfs_node *root_d;
    uint8_t buffer[16];
    uint32_t length = 0;

    root_a = tmpfs_create_root(1024u);
    root_b = tmpfs_create_root(1024u);
    root_c = tmpfs_create_root(1024u);
    if (root_a == 0 || root_b == 0 || root_c == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root_a, "tmpfs", 1, tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/a.txt", "A", 1u) != 0 ||
        vfs_mount(vfs, "/mnt/tmp/child", root_b, "tmpfs", 1,
                  tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/child/b.txt", "B", 1u) != 0 ||
        vfs_mount(vfs, "/mnt/tmp/child/deep", root_c, "tmpfs", 1,
                  tmpfs_ops()) != 0 ||
        vfs_write_file(vfs, "/mnt/tmp/child/deep/c.txt", "C", 1u) != 0) {
        return fail("adv_mount_tree_setup");
    }
    vfs_node_release(root_a);
    vfs_node_release(root_b);
    vfs_node_release(root_c);
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/a.txt", buffer, sizeof(buffer),
                      &length) != 0 || length != 1u || buffer[0] != 'A' ||
        vfs_read_file(vfs, "/mnt/tmp/child/b.txt", buffer, sizeof(buffer),
                      &length) != 0 || length != 1u || buffer[0] != 'B' ||
        vfs_read_file(vfs, "/mnt/tmp/child/deep/c.txt", buffer,
                      sizeof(buffer), &length) != 0 ||
        length != 1u || buffer[0] != 'C') {
        return fail("adv_mount_tree_longest");
    }
    root_b2 = tmpfs_create_root(1024u);
    if (root_b2 == 0 ||
        vfs_mount(vfs, "/mnt/tmp/child", root_b2, "tmpfs", 1,
                  tmpfs_ops()) != 0) {
        return fail("adv_mount_child_replace");
    }
    vfs_node_release(root_b2);
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/child/deep/c.txt", buffer,
                      sizeof(buffer), &length) != 0 ||
        length != 1u || buffer[0] != 'C') {
        return fail("adv_mount_child_deep_c");
    }
    if (vfs_path_exists(vfs, "/mnt/tmp/child/b.txt") != 0) {
        return fail("adv_mount_child_old_b");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/a.txt", buffer, sizeof(buffer),
                      &length) != 0 || length != 1u || buffer[0] != 'A') {
        return fail("adv_mount_child_parent_a");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/child/b2.txt", "B2", 2u) != 0) {
        return fail("adv_mount_child_replacement_usable");
    }
    root_d = tmpfs_create_root(1024u);
    if (root_d == 0 ||
        vfs_mount(vfs, "/mnt/tmp", root_d, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("adv_mount_parent_replace");
    }
    vfs_node_release(root_d);
    if (vfs_path_exists(vfs, "/mnt/tmp/a.txt") != 0) {
        return fail("adv_mount_parent_old_a");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/d.txt", "D", 1u) != 0) {
        return fail("adv_mount_parent_usable");
    }
    if (vfs_write_file(vfs, "/mnt/tmp/child/b3.txt", "B3", 2u) != 0) {
        return fail("adv_mount_parent_child_preserved");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/child/b2.txt", buffer, sizeof(buffer),
                      &length) != 0 || length != 2u ||
        memcmp(buffer, "B2", 2u) != 0) {
        return fail("adv_mount_parent_child_b2");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/child/deep/c.txt", buffer,
                      sizeof(buffer), &length) != 0 ||
        length != 1u || buffer[0] != 'C') {
        return fail("adv_mount_parent_deep_preserved");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/tmp/d.txt", buffer, sizeof(buffer),
                      &length) != 0 || length != 1u || buffer[0] != 'D') {
        return fail("adv_mount_parent_data");
    }

    serial_puts("RBOS_L5_VFS_MOUNT_REPLACE_OK\n");
    return 0;
}

static int test_devfs(struct vfs *vfs)
{
    struct vfs_node *root = devfs_create();
    uint8_t buffer[16];
    uint32_t length = 1;

    if (root == 0) {
        return fail("devfs_create");
    }
    if (vfs_mount(vfs, "/dev", root, "devfs", 1, devfs_ops()) != 0) {
        return fail("devfs_mount");
    }
    vfs_node_release(root);
    if (vfs_path_exists(vfs, "/dev/uart") == 0 ||
        vfs_path_exists(vfs, "/dev/null") == 0 ||
        vfs_path_exists(vfs, "/dev/random") == 0 ||
        vfs_path_exists(vfs, "/dev/urandom") == 0) {
        return fail("devfs_lookup");
    }
    {
        struct vfs_node *null_node = vfs_lookup(vfs, "/dev/null");
        uint32_t mode;
        int tfd = -1;
        uint32_t written = 0;

        if (null_node == 0) {
            return fail("devfs_mode_lookup");
        }
        mode = null_node->mode;
        if (vfs_open(vfs, "/dev/null", VFS_O_RDWR, &tfd) != 0) {
            return fail("devfs_mode_open_initial");
        }
        null_node->mode = 0u;
        length = 1u;
        if (vfs_read_file(vfs, "/dev/null", buffer, sizeof(buffer),
                          &length) == 0 ||
            vfs_write_file(vfs, "/dev/null", "x", 1u) == 0 ||
            vfs_open(vfs, "/dev/null", VFS_O_READ, &tfd) == 0 ||
            vfs_open(vfs, "/dev/null", VFS_O_WRITE, &tfd) == 0 ||
            vfs_read_fd(vfs, tfd, buffer, sizeof(buffer), &length) == 0 ||
            vfs_write_fd(vfs, tfd, "x", 1u, &written) == 0) {
            return fail("devfs_mode_none");
        }
        null_node->mode = 0444u;
        if (vfs_write_file(vfs, "/dev/null", "x", 1u) == 0 ||
            vfs_open(vfs, "/dev/null", VFS_O_WRITE, &tfd) == 0 ||
            vfs_read_file(vfs, "/dev/null", buffer, sizeof(buffer),
                          &length) != 0) {
            return fail("devfs_mode_readonly");
        }
        null_node->mode = 0222u;
        if (vfs_read_file(vfs, "/dev/null", buffer, sizeof(buffer),
                          &length) == 0 ||
            vfs_open(vfs, "/dev/null", VFS_O_READ, &tfd) == 0) {
            return fail("devfs_mode_writeonly");
        }
        null_node->mode = mode;
        if (vfs_close(vfs, tfd) != 0) {
            return fail("devfs_mode_close");
        }
        vfs_node_release(null_node);
        serial_puts("RBOS_L5_DEVFS_MODE_OK\n");
    }
    if (vfs_write_file(vfs, "/dev/null", "discard", 7) != 0) {
        return fail("devfs_null_write");
    }
    if (vfs_read_file(vfs, "/dev/null", buffer, sizeof(buffer), &length) != 0 ||
        length != 0) {
        return fail("devfs_null_read");
    }

    {
        static const uint8_t contribution[32] = {
            0x4d, 0xa1, 0x0e, 0xf7, 0x63, 0x9b, 0x28, 0xc5,
            0x71, 0xd2, 0x36, 0x8a, 0xef, 0x14, 0x59, 0xb7,
            0x02, 0x9d, 0x46, 0xe3, 0x7c, 0x18, 0xba, 0x55,
            0xcf, 0x31, 0x86, 0x6e, 0xa9, 0x07, 0xd4, 0x2b
        };
        const struct entropy_stats *stats = entropy_get_stats();
        uint64_t reseeds_before = stats->reseeds;

        if (vfs_write_file(vfs, "/dev/random", contribution,
                           sizeof(contribution)) != 0 ||
            vfs_write_file(vfs, "/dev/urandom", contribution,
                           sizeof(contribution)) != 0 ||
            stats->reseeds != reseeds_before + 2u) {
            return fail("devfs_random_write");
        }
        serial_puts("RBOS_L5_DEVFS_RANDOM_WRITE_OK RANDOM=1 URANDOM=1 RESEEDS=");
        serial_write_hex(stats->reseeds);
        serial_puts("\n");
    }

    {
        static uint8_t large_contribution[
            ENTROPY_MAX_CONTRIBUTION_BYTES +
            ENTROPY_CONTRIBUTION_CHUNK_BYTES];
        const struct entropy_stats *stats = entropy_get_stats();
        uint64_t reseeds_before = stats->reseeds;
        uint32_t expected_chunks =
            (ENTROPY_MAX_CONTRIBUTION_BYTES +
             ENTROPY_CONTRIBUTION_CHUNK_BYTES - 1u) /
            ENTROPY_CONTRIBUTION_CHUNK_BYTES;

        for (uint32_t index = 0; index < sizeof(large_contribution);
             ++index) {
            large_contribution[index] = (uint8_t)(index * 31u + 7u);
        }

        if (vfs_write_file(vfs, "/dev/random", large_contribution,
                           sizeof(large_contribution)) != 0 ||
            stats->reseeds != reseeds_before + expected_chunks) {
            return fail("devfs_random_write_cap");
        }
        serial_puts("RBOS_L5_DEVFS_RANDOM_WRITE_CAP_OK BYTES=");
        serial_write_hex(sizeof(large_contribution));
        serial_puts(" CHUNKS=");
        serial_write_hex(expected_chunks);
        serial_puts("\n");
    }

    if (entropy_ready() != 0) {
        uint8_t random_bytes[64];
        uint8_t urandom_bytes[64];
        uint8_t seen[256];
        uint32_t random_length = 0;
        uint32_t urandom_length = 0;
        uint32_t distinct = 0;
        uint32_t checksum = 2166136261u;

        memset(seen, 0, sizeof(seen));
        if (vfs_read_file(vfs, "/dev/random", random_bytes,
                          sizeof(random_bytes), &random_length) != 0 ||
            random_length != sizeof(random_bytes)) {
            return fail("devfs_random_read");
        }
        for (uint32_t index = 0; index < random_length; ++index) {
            if (seen[random_bytes[index]] == 0) {
                seen[random_bytes[index]] = 1;
                ++distinct;
            }
            checksum ^= random_bytes[index];
            checksum *= 16777619u;
        }
        if (distinct < 16u) {
            return fail("devfs_random_entropy");
        }

        if (vfs_read_file(vfs, "/dev/urandom", urandom_bytes,
                          sizeof(urandom_bytes), &urandom_length) != 0 ||
            urandom_length != sizeof(urandom_bytes) ||
            memcmp(random_bytes, urandom_bytes, sizeof(random_bytes)) == 0) {
            return fail("devfs_urandom_read");
        }

        serial_puts("RBOS_L5_DEVFS_RANDOM_OK RANDOM=");
        serial_write_hex(random_length);
        serial_puts(" URANDOM=");
        serial_write_hex(urandom_length);
        serial_puts(" DISTINCT=");
        serial_write_hex(distinct);
        serial_puts(" CHECKSUM=");
        serial_write_hex(checksum);
        serial_puts("\n");
    } else {
        uint32_t rejected_length = sizeof(buffer);

        if (vfs_read_file(vfs, "/dev/random", buffer, sizeof(buffer),
                          &rejected_length) == 0 ||
            rejected_length != 0) {
            return fail("devfs_random_weak");
        }
        serial_puts("RBOS_L5_DEVFS_RANDOM_NOT_READY\n");
    }

    serial_puts("RBOS_L5_DEVFS_OK NODES=4\n");
    return 0;
}

static int buffer_contains(const uint8_t *buffer, uint32_t length,
                           const char *needle)
{
    size_t needle_length = vfs_strlen(needle);

    if (needle_length == 0 || needle_length > length) {
        return 0;
    }

    for (uint32_t index = 0; index + needle_length <= length; ++index) {
        if (memcmp(buffer + index, needle, needle_length) == 0) {
            return 1;
        }
    }

    return 0;
}

static uint32_t buffer_count(const uint8_t *buffer, uint32_t length,
                             const char *needle)
{
    size_t needle_length = vfs_strlen(needle);
    uint32_t count = 0;

    if (needle_length == 0 || needle_length > length) {
        return 0;
    }

    for (uint32_t index = 0; index + needle_length <= length; ++index) {
        if (memcmp(buffer + index, needle, needle_length) == 0) {
            ++count;
        }
    }

    return count;
}

static void format_label_value(char *out, uint32_t capacity, const char *label,
                               uint64_t value)
{
    struct kobjfs_buf buf;

    kobjfs_buf_init(&buf, out, capacity - 1u);
    kobjfs_buf_puts(&buf, label);
    kobjfs_buf_dec(&buf, value);
    if (buf.overflow == 0) {
        out[buf.length] = '\0';
    } else {
        out[0] = '\0';
    }
}

static int check_decimal_file(struct vfs *vfs, const char *path,
                              uint64_t expected, const char *stage)
{
    uint8_t buffer[64];
    uint32_t length = 0;
    char expected_text[64];

    if (vfs_read_file(vfs, path, buffer, sizeof(buffer), &length) != 0) {
        return fail(stage);
    }

    format_label_value(expected_text, sizeof(expected_text), "", expected);
    if (length != vfs_strlen(expected_text) + 1u ||
        memcmp(buffer, expected_text, length - 1u) != 0 ||
        buffer[length - 1u] != '\n') {
        return fail(stage);
    }

    return 0;
}

static int test_procfs(struct vfs *vfs)
{
    struct vfs_node *root = procfs_create();
    uint8_t buffer[2048];
    uint32_t length = 0;
    uint32_t entries = 0;
    uint32_t cpus = smp_cpu_count();
    uint32_t cpu_entries;
    char expected_text[64];

    if (root == 0) {
        return fail("procfs_create");
    }
    if (vfs_mount(vfs, "/proc", root, "procfs", 0, procfs_ops()) != 0) {
        return fail("procfs_mount");
    }
    vfs_node_release(root);
    if (vfs_path_exists(vfs, "/proc/cpuinfo") == 0 ||
        vfs_path_exists(vfs, "/proc/meminfo") == 0 ||
        vfs_path_exists(vfs, "/proc/uptime") == 0 ||
        vfs_path_exists(vfs, "/proc/version") == 0) {
        return fail("procfs_lookup");
    }

    if (vfs_read_file(vfs, "/proc/cpuinfo", buffer, sizeof(buffer), &length) !=
        0) {
        return fail("procfs_cpuinfo_read");
    }
    if (cpus == 0) {
        cpus = 1;
    }
    cpu_entries = buffer_count(buffer, length, "processor\t:");
    if (cpu_entries != cpus ||
        buffer_contains(buffer, length, "cpu_count\t:") == 0) {
        return fail("procfs_cpuinfo_state");
    }

    length = 0;
    if (vfs_read_file(vfs, "/proc/meminfo", buffer, sizeof(buffer), &length) !=
        0) {
        return fail("procfs_meminfo_read");
    }
    format_label_value(expected_text, sizeof(expected_text),
                       "PhysTotalFrames: ", pmm_total_frames());
    if (buffer_contains(buffer, length, "MemTotal:") == 0 ||
        buffer_contains(buffer, length, "PhysFreeFrames:") == 0 ||
        buffer_contains(buffer, length, "HeapFree:") == 0 ||
        buffer_contains(buffer, length, expected_text) == 0) {
        return fail("procfs_meminfo_state");
    }

    length = 0;
    if (vfs_read_file(vfs, "/proc/uptime", buffer, sizeof(buffer), &length) !=
        0 || length == 0 ||
        buffer_contains(buffer, length, "TickHz:") == 0) {
        return fail("procfs_uptime");
    }

    length = 0;
    if (vfs_read_file(vfs, "/proc/version", buffer, sizeof(buffer), &length) !=
        0 || buffer_contains(buffer, length, "Redblue Sovereign OS") == 0) {
        return fail("procfs_version");
    }

    if (vfs_list(vfs, "/proc", 0, 0, &entries) != 0 || entries < 4) {
        return fail("procfs_list");
    }

    serial_puts("RBOS_L5_PROC_OK FILES=");
    serial_write_hex(entries);
    serial_puts(" CPUS=");
    serial_write_hex(cpus);
    serial_puts(" CPUINFO=");
    serial_write_hex(cpu_entries);
    serial_puts(" MEM_FREE=");
    serial_write_hex(pmm_free_frames());
    serial_puts("\n");

    return 0;
}

static int test_sysfs(struct vfs *vfs)
{
    struct vfs_node *root = sysfs_create();
    uint8_t buffer[64];
    uint32_t length = 0;
    uint32_t entries = 0;
    uint32_t cpu_entries = 0;
    uint32_t cpus = smp_cpu_count();
    const struct smp_cpu *cpu0;
    uint32_t expected_online;

    if (root == 0) {
        return fail("sysfs_create");
    }
    if (vfs_mount(vfs, "/sys", root, "sysfs", 0, sysfs_ops()) != 0) {
        return fail("sysfs_mount");
    }
    vfs_node_release(root);
    if (cpus == 0) {
        cpus = 1;
    }
    if (vfs_path_exists(vfs, "/sys/cpu/cpu0/online") == 0 ||
        vfs_path_exists(vfs, "/sys/cpu/cpu0/apic_id") == 0 ||
        vfs_path_exists(vfs, "/sys/memory/total_frames") == 0 ||
        vfs_path_exists(vfs, "/sys/devices/count") == 0) {
        return fail("sysfs_lookup");
    }

    cpu0 = smp_get_cpu(0);
    expected_online = cpu0 != 0 ? cpu0->online : 0u;
    if (check_decimal_file(vfs, "/sys/cpu/cpu0/online", expected_online,
                           "sysfs_cpu_online") != 0) {
        return -1;
    }
    if (vfs_list(vfs, "/sys/cpu", 0, 0, &cpu_entries) != 0 ||
        cpu_entries != cpus) {
        return fail("sysfs_cpu_count");
    }
    if (check_decimal_file(vfs, "/sys/memory/total_frames",
                           pmm_total_frames(), "sysfs_mem_total") != 0) {
        return -1;
    }
    if (check_decimal_file(vfs, "/sys/devices/count",
                           sysfs_pci_device_count(), "sysfs_device_count") !=
        0) {
        return -1;
    }
    if (sysfs_pci_device_count() == 0) {
        return fail("sysfs_device_empty");
    }

    if (block_ready() != 0) {
        if (vfs_path_exists(vfs, "/sys/block/rbd0/capacity") == 0 ||
            vfs_path_exists(vfs, "/sys/block/rbd0/backend") == 0) {
            return fail("sysfs_block_lookup");
        }
        if (check_decimal_file(vfs, "/sys/block/rbd0/capacity",
                               block_capacity(), "sysfs_block_capacity") != 0) {
            return -1;
        }
        length = 0;
        if (vfs_read_file(vfs, "/sys/block/rbd0/backend", buffer,
                          sizeof(buffer), &length) != 0 ||
            length == 0) {
            return fail("sysfs_block_backend");
        }
        serial_puts("RBOS_L5_SYSFS_BLOCK_OK READY=1 CAPACITY=");
        serial_write_hex(block_capacity());
        serial_puts("\n");
    }

    if (vfs_list(vfs, "/sys", 0, 0, &entries) != 0 || entries < 4) {
        return fail("sysfs_list");
    }

    serial_puts("RBOS_L5_SYSFS_CPU_OK CPUS=");
    serial_write_hex(cpus);
    serial_puts(" ONLINE=");
    serial_write_hex(expected_online);
    serial_puts("\n");
    serial_puts("RBOS_L5_SYSFS_MEM_OK TOTAL=");
    serial_write_hex(pmm_total_frames());
    serial_puts(" FREE=");
    serial_write_hex(pmm_free_frames());
    serial_puts(" HEAP_FREE=");
    serial_write_hex(heap_free_space());
    serial_puts("\n");
    serial_puts("RBOS_L5_SYSFS_DEV_OK DEVICES=");
    serial_write_hex(sysfs_pci_device_count());
    serial_puts("\n");
    serial_puts("RBOS_L5_SYSFS_OK CPUS=");
    serial_write_hex(cpus);
    serial_puts(" DEVICES=");
    serial_write_hex(sysfs_pci_device_count());
    serial_puts(" BLOCK=");
    serial_write_hex(block_ready() != 0 ? 1u : 0u);
    serial_puts(" ENTRIES=");
    serial_write_hex(entries);
    serial_puts("\n");

    return 0;
}

static void dump_entries(struct vfs *vfs, const char *directory,
                         const char *prefix)
{
    struct vfs_dirent entries[16];
    uint32_t count = 0;

    if (vfs_list(vfs, directory, entries, 16, &count) != 0) {
        return;
    }

    for (uint32_t index = 0; index < count && index < 16; ++index) {
        serial_puts("RBOS_L5_TARFS_ENTRY ");
        serial_puts(prefix);
        serial_puts(entries[index].name);
        serial_puts(" TYPE=");
        serial_write_hex((uint64_t)entries[index].type);
        serial_puts(" SIZE=");
        serial_write_hex(entries[index].size);
        serial_puts("\n");
    }
}

static int test_tarfs(struct vfs *vfs)
{
    struct vfs_node *root;
    uint8_t buffer[128];
    uint32_t length = 0;
    uint32_t files = 0;

    if (tarfs_verify(rbos_initrd_tar, rbos_initrd_tar_len, &files) != 0) {
        return fail("tarfs_verify");
    }

    root = tarfs_create(rbos_initrd_tar, rbos_initrd_tar_len);
    if (root == 0) {
        return fail("tarfs_create");
    }
    if (vfs_mount(vfs, "/initrd", root, "tarfs", 0, tarfs_ops()) != 0) {
        return fail("tarfs_mount");
    }
    vfs_node_release(root);

    if (vfs_read_file(vfs, "/initrd/etc/motd", buffer, sizeof(buffer),
                      &length) != 0) {
        return fail("tarfs_read");
    }
    if (length != sizeof(tarfs_motd) - 1u ||
        memcmp(buffer, tarfs_motd, length) != 0) {
        return fail("tarfs_compare");
    }

    dump_entries(vfs, "/initrd", "/");
    dump_entries(vfs, "/initrd/etc", "/etc/");
    dump_entries(vfs, "/initrd/docs", "/docs/");
    dump_entries(vfs, "/initrd/bin", "/bin/");

    serial_puts("RBOS_L5_TARFS_LIST_OK COUNT=");
    serial_write_hex(files);
    serial_puts("\n");
    serial_puts("RBOS_L5_TARFS_READ_OK PATH=/etc/motd SIZE=");
    serial_write_hex(length);
    serial_puts(" CHECKSUM=");
    serial_write_hex(checksum32(buffer, length));
    serial_puts("\n");
    serial_puts("RBOS_L5_TARFS_OK FILES=");
    serial_write_hex(files);
    serial_puts("\n");

    return 0;
}

static int check_simplefs_payload(struct vfs *vfs, const char *stage)
{
    uint8_t buffer[128];
    uint32_t length = 0;

    if (vfs_read_file(vfs, L5_SIMPLEFS_PATH, buffer, sizeof(buffer), &length) !=
        0) {
        return fail(stage);
    }
    if (length != sizeof(simplefs_payload) - 1u ||
        memcmp(buffer, simplefs_payload, length) != 0) {
        return fail(stage);
    }

    return 0;
}

static void fill_simplefs_large(uint8_t *buffer, uint32_t length)
{
    for (uint32_t index = 0; index < length; ++index) {
        buffer[index] =
            (uint8_t)((index * 31u + (index >> 7) * 13u + 0x5Au) & 0xFFu);
    }
}

static int verify_simplefs_large(const uint8_t *buffer, uint32_t length)
{
    for (uint32_t index = 0; index < length; ++index) {
        uint8_t expected =
            (uint8_t)((index * 31u + (index >> 7) * 13u + 0x5Au) & 0xFFu);

        if (buffer[index] != expected) {
            return -1;
        }
    }

    return 0;
}

static int check_simplefs_large(struct vfs *vfs, const char *stage)
{
    uint32_t length = 0;

    memset(simplefs_large_buffer, 0, sizeof(simplefs_large_buffer));
    if (vfs_read_file(vfs, L5_SIMPLEFS_LARGE_PATH, simplefs_large_buffer,
                      sizeof(simplefs_large_buffer), &length) != 0) {
        return fail(stage);
    }
    if (length != L5_SIMPLEFS_LARGE_BYTES ||
        verify_simplefs_large(simplefs_large_buffer, length) != 0) {
        return fail(stage);
    }

    return 0;
}

static int ext2_entry_named(const struct vfs_dirent *entries, uint32_t count,
                            const char *name)
{
    for (uint32_t index = 0; index < count; ++index) {
        if (vfs_streq(entries[index].name, name)) {
            return 1;
        }
    }

    return 0;
}

static uint8_t ext2_pattern_byte(uint64_t index)
{
    return (uint8_t)((index * 31u + (index >> 7) * 13u + 0x5Au) & 0xFFu);
}

static int verify_ext2_pattern(const uint8_t *buffer, uint32_t length,
                               uint64_t start_index)
{
    for (uint32_t index = 0; index < length; ++index) {
        if (buffer[index] != ext2_pattern_byte(start_index + index)) {
            return -1;
        }
    }

    return 0;
}

static int verify_ext2_indirect(const uint8_t *buffer, uint32_t length)
{
    return verify_ext2_pattern(buffer, length, 0);
}

static void serial_puts_escaped(const char *text)
{
    static const char digits[] = "0123456789abcdef";
    const uint8_t *bytes = (const uint8_t *)text;

    if (text == 0) {
        return;
    }

    while (*bytes != 0) {
        uint8_t byte = *bytes++;

        if (byte >= 0x20u && byte <= 0x7Eu && byte != '\\') {
            serial_putc((char)byte);
        } else {
            serial_puts("\\x");
            serial_putc(digits[(byte >> 4) & 0xFu]);
            serial_putc(digits[byte & 0xFu]);
        }
    }
}

static int ext2_read_range(struct vfs *vfs, const char *path,
                           uint64_t offset, uint32_t length,
                           uint8_t *buffer, uint32_t *out_length)
{
    int fd = -1;
    int result;

    if (out_length == 0) {
        return -1;
    }
    *out_length = 0;

    if (vfs_open(vfs, path, VFS_O_READ, &fd) != 0) {
        return -1;
    }
    if (vfs_seek(vfs, fd, offset) != 0) {
        (void)vfs_close(vfs, fd);
        return -1;
    }

    result = vfs_read_fd(vfs, fd, buffer, length, out_length);
    if (vfs_close(vfs, fd) != 0) {
        return -1;
    }

    return result;
}

static int test_ext2_edge_reads(struct vfs *vfs)
{
    uint32_t length = 0;

    if (ext2_read_range(vfs, L5_EXT2_INDIRECT_PATH, 1000u, 3000u,
                        ext2_range_buffer, &length) != 0 ||
        length != 3000u ||
        verify_ext2_pattern(ext2_range_buffer, length, 1000u) != 0) {
        return fail("ext2_cross_block_read");
    }
    serial_puts("RBOS_L5_EXT2_OFFSET_OK PATH=indirect.bin OFFSET=3e8 SIZE=bb8\n");

    length = 0;
    if (ext2_read_range(vfs, L5_EXT2_DOUBLE_PATH,
                        L5_EXT2_DOUBLE_BYTES - 4096u, 4096u,
                        ext2_range_buffer, &length) != 0 ||
        length != 4096u ||
        verify_ext2_pattern(ext2_range_buffer, length,
                            L5_EXT2_DOUBLE_BYTES - 4096u) != 0) {
        return fail("ext2_double_indirect_read");
    }
    serial_puts("RBOS_L5_EXT2_DOUBLE_INDIRECT_OK SIZE=");
    serial_write_hex(L5_EXT2_DOUBLE_BYTES);
    serial_puts("\n");

    length = 0;
    if (ext2_read_range(vfs, L5_EXT2_TRIPLE_PATH,
                        L5_EXT2_TRIPLE_BLOCK_INDEX * 1024u, 1024u,
                        ext2_range_buffer, &length) != 0 ||
        length != 1024u ||
        verify_ext2_pattern(ext2_range_buffer, length, 0) != 0) {
        return fail("ext2_triple_indirect_read");
    }
    serial_puts("RBOS_L5_EXT2_TRIPLE_INDIRECT_OK BLOCK=");
    serial_write_hex(L5_EXT2_TRIPLE_BLOCK_INDEX);
    serial_puts("\n");

    length = 0;
    if (ext2_read_range(vfs, L5_EXT2_HOLE_PATH, 0, L5_EXT2_HOLE_BYTES,
                        ext2_range_buffer, &length) != 0 ||
        length != L5_EXT2_HOLE_BYTES) {
        return fail("ext2_hole_read");
    }
    for (uint32_t index = 0; index < L5_EXT2_HOLE_BYTES; ++index) {
        uint32_t block = index / 1024u;

        if (block == L5_EXT2_HOLE_BLOCK) {
            if (ext2_range_buffer[index] != 0) {
                return fail("ext2_hole_not_zero");
            }
        } else if (ext2_range_buffer[index] != ext2_pattern_byte(index)) {
            return fail("ext2_hole_pattern");
        }
    }
    serial_puts("RBOS_L5_EXT2_HOLE_OK SIZE=");
    serial_write_hex(L5_EXT2_HOLE_BYTES);
    serial_puts("\n");

    length = 0;
    if (ext2_read_range(vfs, L5_EXT2_PATH,
                        (uint32_t)(sizeof(ext2_motd) - 1u) - 5u, 100u,
                        ext2_range_buffer, &length) != 0 ||
        length != 5u ||
        memcmp(ext2_range_buffer, ext2_motd + sizeof(ext2_motd) - 1u - 5u,
               5u) != 0) {
        return fail("ext2_eof_read");
    }
    length = 99;
    if (ext2_read_range(vfs, L5_EXT2_PATH,
                        (uint32_t)(sizeof(ext2_motd) - 1u) + 100u, 100u,
                        ext2_range_buffer, &length) != 0 ||
        length != 0u) {
        return fail("ext2_past_eof_read");
    }
    serial_puts("RBOS_L5_EXT2_EOF_OK\n");

    return 0;
}

static int test_ext2_hardening(struct vfs *vfs)
{
    const struct ext2_stats *stats = ext2_get_stats();
    static const char *large_names[8] = {
        "file0000", "file0001", "file0002", "file0003",
        "file0004", "file0005", "file0006", "file0007"
    };
    struct vfs_dirent entries[8];
    uint32_t count = 0;
    uint32_t large_count = 0;
    uint32_t length = 0;
    uint64_t blocks_before = 0;
    uint64_t blocks_after = 0;
    uint64_t incomplete_before = 0;

    if (vfs_list(vfs, L5_EXT2_BAD_PATH, entries, 8, &count) != 0 ||
        count != 1u || ext2_entry_named(entries, count, "ok2.txt") == 0) {
        return fail("ext2_bad_entry_skip");
    }
    length = 0;
    if (vfs_read_file(vfs, "/mnt/ext2/bad/ok2.txt", ext2_range_buffer,
                      sizeof(ext2_range_buffer), &length) != 0 ||
        length != 6u || memcmp(ext2_range_buffer, "hello\n", 6u) != 0) {
        return fail("ext2_bad_entry_following_file");
    }
    if (vfs_path_exists(vfs, "/mnt/ext2/bad/ok1.txt") != 0) {
        return fail("ext2_bad_entry_exposed");
    }

    count = 0;
    if (vfs_list(vfs, L5_EXT2_LOOP_PATH, entries, 8, &count) != 0 ||
        ext2_entry_named(entries, count, "file.txt") == 0 ||
        ext2_entry_named(entries, count, "self") != 0) {
        return fail("ext2_cycle_rejected");
    }
    if (vfs_path_exists(vfs, "/mnt/ext2/loop/self") != 0) {
        return fail("ext2_cycle_exposed");
    }

    count = 0;
    if (vfs_list(vfs, "/mnt/ext2/inject", entries, 8, &count) != 0 ||
        count != 0u) {
        return fail("ext2_control_name_rejected");
    }

    count = 0;
    if (vfs_list(vfs, L5_EXT2_BADREC_PATH, entries, 8, &count) != 0 ||
        count != 0u) {
        return fail("ext2_malformed_reclen_rejected");
    }

    large_count = 0;
    if (vfs_list(vfs, L5_EXT2_LARGE_PATH, entries, 8, &large_count) != 0 ||
        large_count != L5_EXT2_LARGE_CAP) {
        return fail("ext2_large_dir_cap");
    }
    for (uint32_t index = 0; index < 8; ++index) {
        if (ext2_entry_named(entries, 8, large_names[index]) == 0) {
            return fail("ext2_large_dir_subset");
        }
    }
    serial_puts("RBOS_L5_EXT2_LARGE_CAP ENTRIES=");
    serial_write_hex(large_count);
    serial_puts("\n");

    blocks_before = stats->dir_blocks_skipped;
    incomplete_before = stats->dir_incomplete_scans;
    count = 0;
    if (vfs_list(vfs, L5_EXT2_SKIP_PATH, entries, 8, &count) != 0 ||
        count == 0u) {
        return fail("ext2_skipdir_list");
    }
    blocks_after = stats->dir_blocks_skipped;
    if (blocks_after <= blocks_before) {
        return fail("ext2_skipdir_block_skip");
    }
    count = 0;
    if (vfs_list(vfs, L5_EXT2_SKIP_PATH, entries, 8, &count) != 0 ||
        count == 0u) {
        return fail("ext2_skipdir_retry_list");
    }
    if (stats->dir_blocks_skipped <= blocks_after ||
        stats->dir_incomplete_scans <= incomplete_before) {
        return fail("ext2_skipdir_retry");
    }
    serial_puts("RBOS_L5_EXT2_SKIP_RETRY BLOCKS=");
    serial_write_hex(stats->dir_blocks_skipped - blocks_before);
    serial_puts(" INCOMPLETE=");
    serial_write_hex(stats->dir_incomplete_scans - incomplete_before);
    serial_puts("\n");

    if (vfs_path_exists(vfs, L5_EXT2_LINK_PATH) != 0) {
        return fail("ext2_symlink_exposed");
    }
    if (vfs_path_exists(vfs, L5_EXT2_FIFO_PATH) != 0) {
        return fail("ext2_fifo_exposed");
    }
    serial_puts("RBOS_L5_EXT2_SPECIAL_SKIPPED SYMLINK=0 FIFO=0\n");

    length = 99;
    if (vfs_read_file(vfs, L5_EXT2_EMPTY_PATH, ext2_range_buffer,
                      sizeof(ext2_range_buffer), &length) != 0 ||
        length != 0u) {
        return fail("ext2_empty_file");
    }
    serial_puts("RBOS_L5_EXT2_EMPTY_OK\n");

    length = 0;
    if (vfs_read_file(vfs, L5_EXT2_UNICODE_PATH, ext2_range_buffer,
                      sizeof(ext2_range_buffer), &length) != 0 ||
        length != sizeof(ext2_motd) - 1u ||
        memcmp(ext2_range_buffer, ext2_motd, length) != 0) {
        return fail("ext2_unicode_name");
    }
    serial_puts("RBOS_L5_EXT2_UNICODE_OK\n");

    length = 0;
    if (vfs_read_file(vfs, L5_EXT2_BADBLOCK_PATH, ext2_range_buffer,
                      sizeof(ext2_range_buffer), &length) != 0 ||
        length != L5_EXT2_BADBLOCK_BYTES) {
        return fail("ext2_bad_block_read");
    }
    for (uint32_t index = 0; index < 1024u; ++index) {
        if (ext2_range_buffer[index] != ext2_pattern_byte(index)) {
            return fail("ext2_bad_block_prefix");
        }
        if (ext2_range_buffer[1024u + index] != 0) {
            return fail("ext2_bad_block_hole");
        }
    }
    serial_puts("RBOS_L5_EXT2_BADBLOCK_HOLE_OK BAD=");
    serial_write_hex(stats->bad_block_reads);
    serial_puts("\n");

    serial_puts("RBOS_L5_EXT2_HARDENING_OK SKIPPED=");
    serial_write_hex(stats->dir_entries_skipped);
    serial_puts(" TRUNCATED=");
    serial_write_hex(stats->dir_entries_truncated);
    serial_puts(" BLOCKS_SKIPPED=");
    serial_write_hex(stats->dir_blocks_skipped);
    serial_puts(" LARGE_ENTRIES=");
    serial_write_hex(large_count);
    serial_puts(" SPECIAL=");
    serial_write_hex(stats->special_entries_skipped);
    serial_puts(" INCOMPLETE=");
    serial_write_hex(stats->dir_incomplete_scans);
    serial_puts("\n");

    return 0;
}

static int test_ext2(struct vfs *vfs)
{
    const struct ext2_stats *stats;
    struct vfs_dirent entries[8];
    struct vfs_node *first;
    struct vfs_node *second;
    uint32_t count = 0;
    uint32_t length = 0;
    uint64_t misses_before;
    uint64_t misses_after;
    uint8_t buffer[128];
    int read_only = 0;
    int present;

    present = ext2_probe();
    if (present == 0) {
        serial_puts("RBOS_L5_EXT2_ABSENT\n");
        return 0;
    }
    if (present < 0) {
        return fail("ext2_probe");
    }

    if (ext2_mount(vfs, "/mnt/ext2", &read_only) != 0) {
        serial_puts("RBOS_L5_EXT2_MOUNT_UNSUPPORTED\n");
        return 0;
    }
    if (read_only == 0) {
        return fail("ext2_readonly_flag");
    }

    stats = ext2_get_stats();
    serial_puts("RBOS_L5_EXT2_MOUNT_OK READONLY=1 BLOCK_SIZE=");
    serial_write_hex(stats->block_size);
    serial_puts(" INODES=");
    serial_write_hex(stats->inodes_count);
    serial_puts(" GROUPS=");
    serial_write_hex(stats->groups);
    serial_puts("\n");

    if (vfs_list(vfs, "/mnt/ext2", entries, 8, &count) != 0 || count < 3) {
        return fail("ext2_list_root");
    }
    for (uint32_t index = 0; index < count && index < 8; ++index) {
        serial_puts("RBOS_L5_EXT2_ENTRY /");
        serial_puts_escaped(entries[index].name);
        serial_puts(" TYPE=");
        serial_write_hex((uint64_t)entries[index].type);
        serial_puts(" SIZE=");
        serial_write_hex(entries[index].size);
        serial_puts("\n");
    }
    if (ext2_entry_named(entries, count, "etc") == 0 ||
        ext2_entry_named(entries, count, "usr") == 0 ||
        ext2_entry_named(entries, count, "var") == 0) {
        return fail("ext2_list_root_names");
    }

    if (vfs_read_file(vfs, L5_EXT2_PATH, buffer, sizeof(buffer), &length) !=
        0) {
        return fail("ext2_read_motd");
    }
    if (length != sizeof(ext2_motd) - 1u ||
        memcmp(buffer, ext2_motd, length) != 0) {
        return fail("ext2_compare_motd");
    }
    serial_puts("RBOS_L5_EXT2_READ_OK PATH=/etc/motd SIZE=");
    serial_write_hex(length);
    serial_puts(" CHECKSUM=");
    serial_write_hex(checksum32(buffer, length));
    serial_puts("\n");

    misses_before = stats->lookup_misses;
    first = vfs_lookup(vfs, L5_EXT2_NESTED_PATH);
    if (first == 0) {
        return fail("ext2_lookup_nested");
    }
    misses_after = stats->lookup_misses;
    if (misses_after <= misses_before) {
        return fail("ext2_dcache_miss");
    }
    second = vfs_lookup(vfs, L5_EXT2_NESTED_PATH);
    if (second != first || stats->lookup_misses != misses_after) {
        return fail("ext2_dcache_hit");
    }
    vfs_node_release(second);
    vfs_node_release(first);
    serial_puts("RBOS_L5_EXT2_DCACHE_OK MISSES=");
    serial_write_hex(misses_after);
    serial_puts(" SCANS=");
    serial_write_hex(stats->dir_scans);
    serial_puts(" INODES=");
    serial_write_hex(stats->inode_loads);
    serial_puts(" CACHED=");
    serial_write_hex(stats->nodes_cached);
    serial_puts("\n");

    length = 0;
    if (vfs_read_file(vfs, L5_EXT2_NESTED_PATH, buffer, sizeof(buffer),
                      &length) != 0) {
        return fail("ext2_read_nested");
    }
    if (length != sizeof(ext2_nested) - 1u ||
        memcmp(buffer, ext2_nested, length) != 0) {
        return fail("ext2_compare_nested");
    }
    serial_puts("RBOS_L5_EXT2_NESTED_OK PATH=/usr/share/rbos/data.txt SIZE=");
    serial_write_hex(length);
    serial_puts(" CHECKSUM=");
    serial_write_hex(checksum32(buffer, length));
    serial_puts("\n");

    memset(ext2_indirect_buffer, 0, sizeof(ext2_indirect_buffer));
    length = 0;
    if (vfs_read_file(vfs, L5_EXT2_INDIRECT_PATH, ext2_indirect_buffer,
                      sizeof(ext2_indirect_buffer), &length) != 0) {
        return fail("ext2_read_indirect");
    }
    if (length != L5_EXT2_INDIRECT_BYTES ||
        verify_ext2_indirect(ext2_indirect_buffer, length) != 0) {
        return fail("ext2_verify_indirect");
    }
    serial_puts("RBOS_L5_EXT2_INDIRECT_OK SIZE=");
    serial_write_hex(length);
    serial_puts(" CHECKSUM=");
    serial_write_hex(checksum32(ext2_indirect_buffer, length));
    serial_puts("\n");

    if (test_ext2_edge_reads(vfs) != 0) {
        return -1;
    }
    if (test_ext2_hardening(vfs) != 0) {
        return -1;
    }

    if (vfs_write_file(vfs, L5_EXT2_PATH, "x", 1) == 0) {
        return fail("ext2_write_allowed");
    }
    if (vfs_unlink(vfs, L5_EXT2_PATH) == 0) {
        return fail("ext2_unlink_allowed");
    }
    if (vfs_create(vfs, "/mnt/ext2/blocked.txt", 0644u) == 0) {
        return fail("ext2_create_allowed");
    }
    serial_puts("RBOS_L5_EXT2_READONLY_OK WRITE=0 UNLINK=0 CREATE=0\n");

    serial_puts("RBOS_L5_EXT2_OK ENTRIES=");
    serial_write_hex(count);
    serial_puts(" INODE_LOADS=");
    serial_write_hex(stats->inode_loads);
    serial_puts(" BYTES_READ=");
    serial_write_hex(stats->bytes_read);
    serial_puts(" SKIPPED=");
    serial_write_hex(stats->dir_entries_skipped);
    serial_puts(" TRUNCATED=");
    serial_write_hex(stats->dir_entries_truncated);
    serial_puts("\n");

    return 0;
}

static int test_simplefs(struct vfs *vfs)
{
    int fresh = 0;
    struct vfs_dirent entries[8];
    uint32_t count = 0;
    uint32_t length = 0;
    uint32_t written = 0;
    uint8_t buffer[128];
    int fd = -1;

    if (block_ready() == 0) {
        serial_puts("RBOS_L5_SIMPLEFS_ABSENT\n");
        return 0;
    }

    serial_puts("RBOS_L5_SIMPLEFS_BACKEND=");
    serial_puts(block_backend());
    serial_puts(" SECTOR=");
    serial_write_hex(block_device_sector_size());
    serial_puts(" CAPACITY=");
    serial_write_hex(block_capacity());
    serial_puts("\n");

    if (block_capacity() < 12u) {
        serial_puts("RBOS_L5_SIMPLEFS_ABSENT\n");
        return 0;
    }

    if (simplefs_mount(vfs, "/mnt/simplefs", &fresh) != 0) {
        return fail("simplefs_mount");
    }

    if (fresh != 0) {
        if (vfs_write_file(vfs, L5_SIMPLEFS_PATH, simplefs_payload,
                           (uint32_t)(sizeof(simplefs_payload) - 1u)) != 0) {
            return fail("simplefs_write");
        }
        if (check_simplefs_payload(vfs, "simplefs_read") != 0) {
            return -1;
        }

        serial_puts("RBOS_L5_SIMPLEFS_FORMAT_OK\n");
        serial_puts("RBOS_L5_SIMPLEFS_WRITE_OK SIZE=");
        serial_write_hex((uint64_t)(sizeof(simplefs_payload) - 1u));
        serial_puts("\n");
        serial_puts("RBOS_L5_SIMPLEFS_READ_OK SIZE=");
        serial_write_hex((uint64_t)(sizeof(simplefs_payload) - 1u));
        serial_puts(" CHECKSUM=");
        serial_write_hex(checksum32(simplefs_payload,
                                    (uint32_t)(sizeof(simplefs_payload) - 1u)));
        serial_puts("\n");
    } else {
        if (check_simplefs_payload(vfs, "simplefs_persist") != 0) {
            return -1;
        }

        serial_puts("RBOS_L5_SIMPLEFS_REMOUNT_OK\n");
        serial_puts("RBOS_L5_SIMPLEFS_PERSIST_OK SIZE=");
        serial_write_hex((uint64_t)(sizeof(simplefs_payload) - 1u));
        serial_puts(" CHECKSUM=");
        serial_write_hex(checksum32(simplefs_payload,
                                    (uint32_t)(sizeof(simplefs_payload) - 1u)));
        serial_puts("\n");

        if (vfs_write_file(vfs, L5_SIMPLEFS_PATH, simplefs_payload,
                           (uint32_t)(sizeof(simplefs_payload) - 1u)) != 0) {
            return fail("simplefs_rewrite");
        }
        serial_puts("RBOS_L5_SIMPLEFS_WRITE_OK SIZE=");
        serial_write_hex((uint64_t)(sizeof(simplefs_payload) - 1u));
        serial_puts("\n");

        if (vfs_open(vfs, L5_SIMPLEFS_PATH, VFS_O_READ, &fd) != 0) {
            return fail("simplefs_open");
        }
        if (vfs_read_fd(vfs, fd, buffer, sizeof(buffer), &length) != 0) {
            return fail("simplefs_read_fd");
        }
        if (vfs_close(vfs, fd) != 0) {
            return fail("simplefs_close");
        }
        if (length != sizeof(simplefs_payload) - 1u ||
            memcmp(buffer, simplefs_payload, length) != 0) {
            return fail("simplefs_fd_compare");
        }
        serial_puts("RBOS_L5_SIMPLEFS_READ_OK SIZE=");
        serial_write_hex(length);
        serial_puts(" CHECKSUM=");
        serial_write_hex(checksum32(buffer, length));
        serial_puts("\n");
    }

    fill_simplefs_large(simplefs_large_source, L5_SIMPLEFS_LARGE_BYTES);
    if (fresh != 0) {
        if (vfs_write_file(vfs, L5_SIMPLEFS_LARGE_PATH,
                           simplefs_large_source,
                           L5_SIMPLEFS_LARGE_BYTES) != 0) {
            return fail("simplefs_large_write");
        }
        if (check_simplefs_large(vfs, "simplefs_large_read") != 0) {
            return -1;
        }
        serial_puts("RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1 SIZE=");
        serial_write_hex(L5_SIMPLEFS_LARGE_BYTES);
        serial_puts(" CHECKSUM=");
        serial_write_hex(checksum32(simplefs_large_source,
                                    L5_SIMPLEFS_LARGE_BYTES));
        serial_puts("\n");

        {
            int remount_fresh = 1;

            if (simplefs_mount(vfs, "/mnt/simplefs", &remount_fresh) != 0) {
                return fail("simplefs_large_remount");
            }
            if (check_simplefs_large(vfs,
                                     "simplefs_large_remount_read") != 0) {
                return -1;
            }
            if (check_simplefs_payload(vfs,
                                       "simplefs_large_remount_small") != 0) {
                return -1;
            }
            serial_puts("RBOS_L5_SIMPLEFS_LARGE_REMOUNT_OK SIZE=");
            serial_write_hex(L5_SIMPLEFS_LARGE_BYTES);
            serial_puts("\n");
        }
    } else {
        if (check_simplefs_large(vfs, "simplefs_large_persist") != 0) {
            return -1;
        }
        serial_puts("RBOS_L5_SIMPLEFS_LARGE_PERSIST_OK SIZE=");
        serial_write_hex(L5_SIMPLEFS_LARGE_BYTES);
        serial_puts("\n");

        if (vfs_write_file(vfs, L5_SIMPLEFS_LARGE_PATH,
                           simplefs_large_source,
                           L5_SIMPLEFS_LARGE_BYTES) != 0) {
            return fail("simplefs_large_rewrite");
        }
        if (check_simplefs_large(vfs, "simplefs_large_rewrite_read") != 0) {
            return -1;
        }
        serial_puts("RBOS_L5_SIMPLEFS_LARGE_REWRITE_OK SIZE=");
        serial_write_hex(L5_SIMPLEFS_LARGE_BYTES);
        serial_puts("\n");
    }

    if (vfs_list(vfs, "/mnt/simplefs", entries, 8, &count) != 0 || count < 1) {
        return fail("simplefs_list");
    }
    for (uint32_t index = 0; index < count && index < 8; ++index) {
        if (vfs_streq(entries[index].name, "rbos012.txt")) {
            written = 1;
        }
    }
    if (written == 0) {
        return fail("simplefs_list_name");
    }

    serial_puts("RBOS_L5_SIMPLEFS_LIST_OK ENTRIES=");
    serial_write_hex(count);
    serial_puts("\n");
    serial_puts("RBOS_L5_SIMPLEFS_OK FRESH=");
    serial_write_hex(fresh != 0 ? 1u : 0u);
    serial_puts("\n");

    return 0;
}


struct vfs_race_ctx {
    struct vfs *vfs;
    uint32_t expected;
    volatile uint32_t next_role;
    volatile uint32_t ready;
    volatile uint32_t failures;
    volatile uint32_t lookups;
    volatile uint32_t reads;
    volatile uint32_t writes;
    volatile uint32_t unlinks;
};

static void vfs_race_worker(void *arg)
{
    struct vfs_race_ctx *ctx = (struct vfs_race_ctx *)arg;
    uint32_t role;
    uint32_t spin;

    role = __atomic_fetch_add(&ctx->next_role, 1u, __ATOMIC_ACQ_REL);
    __atomic_add_fetch(&ctx->ready, 1u, __ATOMIC_ACQ_REL);
    for (spin = 0; spin < 5000000u; ++spin) {
        if (__atomic_load_n(&ctx->ready, __ATOMIC_ACQUIRE) >= ctx->expected) {
            break;
        }
        __asm__ volatile("pause" : : : "memory");
    }
    if (__atomic_load_n(&ctx->ready, __ATOMIC_ACQUIRE) < ctx->expected) {
        __atomic_add_fetch(&ctx->failures, 1u, __ATOMIC_RELAXED);
        return;
    }

    if (role == 0u) {
        for (uint32_t iteration = 0; iteration < 64u; ++iteration) {
            if (vfs_write_file(ctx->vfs, "/mnt/harden/smp-race.bin",
                               "live", 4u) != 0) {
                __atomic_add_fetch(&ctx->failures, 1u, __ATOMIC_RELAXED);
                return;
            }
            __atomic_add_fetch(&ctx->writes, 1u, __ATOMIC_RELAXED);
            for (spin = 0; spin < 2000u; ++spin) {
                __asm__ volatile("pause" : : : "memory");
            }
            if (vfs_unlink(ctx->vfs, "/mnt/harden/smp-race.bin") != 0) {
                __atomic_add_fetch(&ctx->failures, 1u, __ATOMIC_RELAXED);
                return;
            }
            __atomic_add_fetch(&ctx->unlinks, 1u, __ATOMIC_RELAXED);
            for (spin = 0; spin < 200u; ++spin) {
                __asm__ volatile("pause" : : : "memory");
            }
        }
    } else {
        uint8_t buffer[8];

        for (uint32_t iteration = 0; iteration < 256u; ++iteration) {
            struct vfs_node *node =
                vfs_lookup(ctx->vfs, "/mnt/harden/smp-race.bin");

            if (node != 0) {
                uint32_t length = 0;

                __atomic_add_fetch(&ctx->lookups, 1u, __ATOMIC_RELAXED);
                for (spin = 0; spin < 1000u; ++spin) {
                    __asm__ volatile("pause" : : : "memory");
                }
                memset(buffer, 0, sizeof(buffer));
                if (node->ops == 0 || node->ops->read == 0 ||
                    node->ops->read(node, 0u, buffer, 4u, &length) != 0 ||
                    length != 4u || memcmp(buffer, "live", 4u) != 0) {
                    __atomic_add_fetch(&ctx->failures, 1u,
                                       __ATOMIC_RELAXED);
                } else {
                    __atomic_add_fetch(&ctx->reads, 1u, __ATOMIC_RELAXED);
                }
                vfs_node_release(node);
            }
            for (spin = 0; spin < 50u; ++spin) {
                __asm__ volatile("pause" : : : "memory");
            }
        }
    }
}

static int test_vfs_hardening(struct vfs *vfs)
{
    static const char c1_path[] = "/a\xc2\x85";
    static const char bidi_path[] = "/a\xe2\x80\xae";
    static const char line_path[] = "/a\xe2\x80\xa8";
    static const char isolate_path[] = "/a\xe2\x81\xa6";
    static const char mark_path[] = "/a\xd8\x9c";
    char unterminated[VFS_PATH_MAX + 8];
    char out[VFS_PATH_MAX];
    char parent[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    struct vfs_node *root;
    struct vfs_node *node;
    struct vfs_node *locked;
    struct vfs_node *alias_root;
    struct vfs_node *alias_child;
    struct vfs_stat st;
    uint8_t buffer[16];
    uint32_t length = 0;
    uint32_t written = 0;
    int fd = -1;
    uint32_t checks = 0;

    root = tmpfs_create_root_with_limits(0u, 0u);
    if (root != 0 ||
        tmpfs_create_root_with_limits(0u, 8u) != 0 ||
        tmpfs_create_root_with_limits(8u, 0u) != 0 ||
        tmpfs_create_root(0u) != 0) {
        return fail("hard_limit_zero_reject");
    }
    root = tmpfs_create_root_with_limits(~(uint64_t)0, ~(uint64_t)0);
    if (root != 0 ||
        tmpfs_create_root_with_limits(TMPFS_MAX_BYTES_LIMIT + 1u, 8u) != 0 ||
        tmpfs_create_root_with_limits(8u, TMPFS_MAX_INODES_LIMIT + 1u) != 0 ||
        tmpfs_create_root(TMPFS_MAX_BYTES_LIMIT + 1u) != 0) {
        return fail("hard_limit_over_reject");
    }
    if (vfs_normalize_path("/../a", out) == 0 ||
        vfs_normalize_path_len("/../a", 5u, out) == 0 ||
        vfs_normalize_path("a/../../b", out) == 0 ||
        vfs_path_split("/../a", parent, name) == 0 ||
        vfs_path_split("../../etc/passwd", parent, name) == 0 ||
        vfs_path_exists(vfs, "/../a") != 0 ||
        vfs_write_file(vfs, "/../a", "x", 1u) == 0) {
        return fail("hard_path_escape_reject");
    }
    checks += 3u;
    serial_puts("RBOS_L5_VFS_PATH_EDGE_OK\n");

    memset(unterminated, 'a', sizeof(unterminated));
    {
        char unterminated_name[VFS_NAME_MAX];

        memset(unterminated_name, 'b', sizeof(unterminated_name));
        if (vfs_node_find_child(vfs->root, unterminated_name) != 0) {
            return fail("hard_non_nul_name");
        }
    }
    if (vfs_normalize_path(unterminated, out) == 0 ||
        vfs_path_split(unterminated, parent, name) == 0 ||
        vfs_strlen(unterminated) != VFS_PATH_MAX ||
        vfs_streq(unterminated, unterminated) != 0 ||
        vfs_path_exists(vfs, unterminated) != 0 ||
        vfs_write_file(vfs, unterminated, "x", 1u) == 0) {
        return fail("hard_bounded_strings");
    }
    checks += 1u;

    if (vfs_normalize_path(c1_path, out) == 0 ||
        vfs_normalize_path(bidi_path, out) == 0 ||
        vfs_normalize_path(line_path, out) == 0 ||
        vfs_normalize_path(isolate_path, out) == 0 ||
        vfs_normalize_path(mark_path, out) == 0 ||
        vfs_write_file(vfs, c1_path, "x", 1u) == 0 ||
        vfs_write_file(vfs, bidi_path, "x", 1u) == 0 ||
        vfs_node_create("bad\xc2\x85name", VFS_NODE_FILE, 0644u) != 0 ||
        vfs_node_create("bad\xe2\x80\xaename", VFS_NODE_FILE, 0644u) != 0) {
        return fail("hard_utf8_controls");
    }
    checks += 1u;
    serial_puts("RBOS_L5_VFS_UTF8_EDGE_OK\n");
    root = tmpfs_create_root(4096u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1, tmpfs_ops()) != 0) {
        return fail("hard_perm_mount");
    }
    vfs_node_release(root);
    if (vfs_mkdir(vfs, "/mnt/harden/locked", 0755u) != 0 ||
        vfs_write_file(vfs, "/mnt/harden/locked/inside.txt", "secret", 6u) != 0) {
        return fail("hard_perm_seed");
    }
    locked = vfs_lookup(vfs, "/mnt/harden/locked");
    if (locked == 0) {
        return fail("hard_perm_lookup");
    }
    locked->mode = 0u;
    if (vfs_path_exists(vfs, "/mnt/harden/locked") != 0 ||
        vfs_list(vfs, "/mnt/harden/locked", 0, 0, &length) == 0 ||
        vfs_read_file(vfs, "/mnt/harden/locked/inside.txt", buffer,
                      sizeof(buffer), &length) == 0 ||
        vfs_write_file(vfs, "/mnt/harden/locked/new.txt", "x", 1u) == 0 ||
        vfs_write_file(vfs, "/mnt/harden/locked/inside.txt", "x", 1u) == 0 ||
        vfs_mkdir(vfs, "/mnt/harden/locked/sub", 0755u) == 0 ||
        vfs_unlink(vfs, "/mnt/harden/locked/inside.txt") == 0) {
        return fail("hard_perm_none");
    }
    locked->mode = 0555u;
    length = 0;
    if (vfs_read_file(vfs, "/mnt/harden/locked/inside.txt", buffer,
                      sizeof(buffer), &length) != 0 ||
        length != 6u || memcmp(buffer, "secret", 6u) != 0 ||
        vfs_list(vfs, "/mnt/harden/locked", 0, 0, &length) != 0 ||
        vfs_write_file(vfs, "/mnt/harden/locked/new.txt", "x", 1u) == 0 ||
        vfs_write_file(vfs, "/mnt/harden/locked/inside.txt", "x", 1u) == 0 ||
        vfs_mkdir(vfs, "/mnt/harden/locked/sub", 0755u) == 0 ||
        vfs_unlink(vfs, "/mnt/harden/locked/inside.txt") == 0) {
        return fail("hard_perm_readonly");
    }
    locked->mode = 0755u;
    if (vfs_write_file(vfs, "/mnt/harden/locked/inside.txt", "ok", 2u) != 0 ||
        vfs_mkdir(vfs, "/mnt/harden/locked/sub", 0755u) != 0 ||
        vfs_unlink(vfs, "/mnt/harden/locked/inside.txt") != 0) {
        return fail("hard_perm_rw");
    }
    vfs_node_release(locked);
    checks += 1u;

    alias_root = tmpfs_create_root(1024u);
    if (alias_root == 0 ||
        vfs_mount(vfs, "/mnt/harden", alias_root, "tmpfs", 1,
                  tmpfs_ops()) != 0 ||
        vfs_mkdir(vfs, "/mnt/harden/sub", 0755u) != 0) {
        return fail("hard_alias_setup");
    }
    alias_child = vfs_lookup(vfs, "/mnt/harden/sub");
    if (alias_child == 0 ||
        vfs_mount(vfs, "/mnt/alias2", alias_root, "tmpfs", 0,
                  tmpfs_ops()) == 0 ||
        vfs_mount(vfs, "/mnt/alias3", alias_child, "tmpfs", 0,
                  tmpfs_ops()) == 0) {
        return fail("hard_alias_reject");
    }
    vfs_node_release(alias_child);
    vfs_node_release(alias_root);
    checks += 1u;
    serial_puts("RBOS_L5_VFS_ALIAS_EDGE_OK\n");

    root = tmpfs_create_root(16u * 1024u * 1024u);
    if (root == 0 ||
        vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1, tmpfs_ops()) != 0 ||
        vfs_create(vfs, "/mnt/harden/big.bin", 0644u) != 0 ||
        vfs_open(vfs, "/mnt/harden/big.bin", VFS_O_RDWR, &fd) != 0 ||
        vfs_seek(vfs, fd, 2u * 1024u * 1024u) != 0 ||
        vfs_write_fd(vfs, fd, "Z", 1u, &written) != 0 ||
        written != 1u || vfs_close(vfs, fd) != 0) {
        return fail("hard_tx_large_setup");
    }
    fd = -1;
    node = vfs_lookup(vfs, "/mnt/harden/big.bin");
    if (node == 0 || node->size != 2u * 1024u * 1024u + 1u) {
        return fail("hard_tx_large_lookup");
    }
    written = 0xFFFFFFFFu;
    length = 0u;
    if (vfs_node_set_data_raw(node, "bad", 3u) == 0 ||
        vfs_node_write_data_raw(node, 0u, "x", 1u, &written) == 0 ||
        written != 0u ||
        vfs_node_truncate_data_raw(node, 0u) == 0 ||
        node->size != 2u * 1024u * 1024u + 1u ||
        (vfs_node_write_data(node, 0u, "x",
                             TMPFS_MAX_IO_BYTES + 1u, &written) == 0) ||
        written != 0u ||
        (node->ops->read(node, 0u, buffer, TMPFS_MAX_IO_BYTES + 1u,
                         &length) == 0) ||
        length != 0u) {
        return fail("hard_tx_large_raw_and_io_bounds");
    }
    vfs_node_release(node);
    checks += 2u;
    if (vfs_write_file(vfs, "/mnt/harden/big.bin", "small", 5u) != 0 ||
        vfs_stat(vfs, "/mnt/harden/big.bin", &st) != 0 ||
        st.size != 5u) {
        return fail("hard_tx_large_overwrite");
    }
    memset(buffer, 0, sizeof(buffer));
    length = 0u;
    if (vfs_read_file(vfs, "/mnt/harden/big.bin", buffer,
                      sizeof(buffer), &length) != 0 ||
        length != 5u || memcmp(buffer, "small", 5u) != 0) {
        return fail("hard_tx_large_overwrite_data");
    }
    if (vfs_open(vfs, "/mnt/harden/big.bin", VFS_O_RDWR, &fd) != 0 ||
        vfs_seek(vfs, fd, 2u * 1024u * 1024u) != 0 ||
        vfs_write_fd(vfs, fd, "Q", 1u, &written) != 0 ||
        written != 1u || vfs_close(vfs, fd) != 0) {
        return fail("hard_tx_large_regrow");
    }
    fd = -1;
    if (vfs_write_file(vfs, "/mnt/harden/big.bin", 0, 0u) != 0 ||
        vfs_stat(vfs, "/mnt/harden/big.bin", &st) != 0 ||
        st.size != 0u) {
        return fail("hard_tx_large_truncate_zero");
    }
    if (vfs_unlink(vfs, "/mnt/harden/big.bin") != 0) {
        return fail("hard_tx_large_cleanup");
    }
    vfs_node_release(root);
    checks += 1u;

    {
        struct vfs_node *g1;
        struct vfs_node *g2;
        struct vfs_node *file;
        struct vfs_node *orphan;
        struct vfs_node *dup;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_mkdir(vfs, "/mnt/harden/g1", 0755u) != 0 ||
            vfs_mkdir(vfs, "/mnt/harden/g1/g2", 0755u) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/g1/file", "x", 1u) != 0) {
            return fail("hard_graph_setup");
        }
        g1 = vfs_lookup(vfs, "/mnt/harden/g1");
        g2 = vfs_lookup(vfs, "/mnt/harden/g1/g2");
        file = vfs_lookup(vfs, "/mnt/harden/g1/file");
        orphan = vfs_node_create("orphan", VFS_NODE_FILE, 0644u);
        dup = vfs_node_create("file", VFS_NODE_FILE, 0644u);
        if (g1 == 0 || g2 == 0 || file == 0 || orphan == 0 ||
            dup == 0) {
            return fail("hard_graph_lookup");
        }
        if (vfs_node_add_child(0, orphan) == 0 ||
            vfs_node_add_child(g1, 0) == 0 ||
            vfs_node_add_child(g1, g1) == 0 ||
            vfs_node_add_child(g1, file) == 0 ||
            vfs_node_add_child(g2, g1) == 0 ||
            vfs_node_add_child(g2, root) == 0 ||
            vfs_node_add_child(file, orphan) == 0 ||
            vfs_node_add_child(g1, dup) == 0 ||
            tmpfs_inodes_used(root) != 4u) {
            return fail("hard_graph_reject");
        }
        vfs_node_release(dup);
        vfs_node_release(orphan);
        vfs_node_release(file);
        vfs_node_release(g2);
        vfs_node_release(g1);
        vfs_node_release(root);
        checks += 1u;
    }

    {
        struct vfs_node *held_a;
        struct vfs_node *held_b;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0) {
            return fail("hard_lifetime_setup");
        }
        for (uint32_t cycle = 0; cycle < 16u; ++cycle) {
            if (vfs_write_file(vfs, "/mnt/harden/race.bin", "live", 4u) !=
                    0) {
                return fail("hard_lifetime_seed");
            }
            node = vfs_lookup(vfs, "/mnt/harden/race.bin");
            if (node == 0 || node->size != 4u || node->ops == 0 ||
                node->ops->read == 0) {
                return fail("hard_lifetime_lookup");
            }
            if (vfs_unlink(vfs, "/mnt/harden/race.bin") != 0 ||
                tmpfs_bytes_used(root) != 4u ||
                tmpfs_inodes_used(root) != 2u) {
                return fail("hard_lifetime_unlink");
            }
            memset(buffer, 0, sizeof(buffer));
            length = 0;
            if (node->ops->read(node, 0u, buffer, 4u, &length) != 0 ||
                length != 4u || memcmp(buffer, "live", 4u) != 0) {
                return fail("hard_lifetime_live");
            }
            vfs_node_release(node);
            if (tmpfs_bytes_used(root) != 0u ||
                tmpfs_inodes_used(root) != 1u) {
                return fail("hard_lifetime_release");
            }
        }
        if (vfs_write_file(vfs, "/mnt/harden/race.bin", "live", 4u) != 0) {
            return fail("hard_lifetime_multi_seed");
        }
        held_a = vfs_lookup(vfs, "/mnt/harden/race.bin");
        held_b = vfs_lookup(vfs, "/mnt/harden/race.bin");
        if (held_a == 0 || held_b == 0 || held_a != held_b ||
            vfs_unlink(vfs, "/mnt/harden/race.bin") != 0 ||
            tmpfs_bytes_used(root) != 4u) {
            return fail("hard_lifetime_multi_held");
        }
        vfs_node_release(held_a);
        if (tmpfs_bytes_used(root) != 4u || held_b->size != 4u) {
            return fail("hard_lifetime_multi_ref");
        }
        vfs_node_release(held_b);
        if (tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u) {
            return fail("hard_lifetime_multi_release");
        }
        vfs_node_release(root);
        checks += 1u;
    }

    {
        struct vfs_race_ctx race;
        uint32_t online = smp_online_cpus();

        root = tmpfs_create_root_with_limits(64u * 1024u, 16u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0) {
            return fail("hard_smp_mount");
        }
        memset(&race, 0, sizeof(race));
        race.vfs = vfs;
        race.expected = online;
        if (smp_run_concurrent(vfs_race_worker, &race) != 0) {
            return fail("hard_smp_dispatch");
        }
        if (online < 2u) {
            if (race.failures != 0u || race.writes != 64u ||
                race.unlinks != 64u) {
                return fail("hard_smp_single");
            }
        } else if (race.failures != 0u || race.writes != 64u ||
                   race.unlinks != 64u || race.lookups == 0u ||
                   race.reads == 0u || race.reads > race.lookups) {
            return fail("hard_smp_race");
        }
        if (vfs_path_exists(vfs, "/mnt/harden/smp-race.bin") != 0 &&
            vfs_unlink(vfs, "/mnt/harden/smp-race.bin") != 0) {
            return fail("hard_smp_cleanup");
        }
        if (tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u) {
            return fail("hard_smp_accounting");
        }
        vfs_node_release(root);
        serial_puts("RBOS_L5_TMPFS_VFS_SMP_OK CPUS=");
        serial_write_hex(online);
        serial_puts("\n");
        checks += 1u;
    }

    {
        struct vfs_node *alias_a;
        struct vfs_node *alias_b;
        void *saved_private;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/alias-a.bin", "AAAA", 4u) !=
                0 ||
            vfs_write_file(vfs, "/mnt/harden/alias-b.bin", "BBBB", 4u) !=
                0) {
            return fail("hard_alias_tree_setup");
        }
        alias_a = vfs_lookup(vfs, "/mnt/harden/alias-a.bin");
        alias_b = vfs_lookup(vfs, "/mnt/harden/alias-b.bin");
        if (alias_a == 0 || alias_b == 0 ||
            alias_a->private == 0 || alias_b->private == 0 ||
            alias_a->private == alias_b->private) {
            return fail("hard_alias_tree_lookup");
        }
        saved_private = alias_b->private;
        alias_b->private = alias_a->private;
        memset(buffer, 0, sizeof(buffer));
        length = 0u;
        written = 0xFFFFFFFFu;
        if (vfs_read_file(vfs, "/mnt/harden/alias-b.bin", buffer,
                          sizeof(buffer), &length) == 0 ||
            vfs_write_file(vfs, "/mnt/harden/alias-b.bin", "x", 1u) == 0 ||
            alias_b->ops->truncate(alias_b, 0u) == 0 ||
            vfs_unlink(vfs, "/mnt/harden/alias-b.bin") == 0 ||
            tmpfs_bytes_used(root) != 0u) {
            return fail("hard_alias_tree_reject");
        }
        alias_b->private = saved_private;
        vfs_node_release(alias_a);
        vfs_node_release(alias_b);
        if (vfs_unlink(vfs, "/mnt/harden/alias-a.bin") != 0 ||
            vfs_unlink(vfs, "/mnt/harden/alias-b.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u) {
            return fail("hard_alias_tree_cleanup");
        }
        vfs_node_release(root);
        checks += 1u;
    }

    if (vfs_write_file(vfs, "/mnt/harden/mal.txt", "abcd", 4u) != 0) {
        return fail("hard_malformed_seed");
    }
    node = vfs_lookup(vfs, "/mnt/harden/mal.txt");
    if (node == 0) {
        return fail("hard_malformed_lookup");
    }
    node->fs_accounted_size = 2u;
    if (vfs_write_file(vfs, "/mnt/harden/mal.txt", "x", 1u) == 0) {
        return fail("hard_malformed_reject");
    }
    node->fs_accounted_size = node->size;
    length = 0;
    if (vfs_read_file(vfs, "/mnt/harden/mal.txt", buffer, sizeof(buffer),
                      &length) != 0 ||
        length != 4u || memcmp(buffer, "abcd", 4u) != 0) {
        return fail("hard_malformed_preserved");
    }
    vfs_node_release(node);
    checks += 1u;

    {
        uint64_t marker[4] = {
            0x1122334455667788ULL, 0x99AABBCCDDEEFF00ULL,
            0x0F1E2D3C4B5A6978ULL, 0x8877665544332211ULL
        };
        struct tmpfs_test_inode *inode;
        struct tmpfs_test_radix *top;
        struct tmpfs_test_radix *mid;
        struct tmpfs_test_radix *leaf;
        struct tmpfs_test_block *block;
        uint8_t *saved_data;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/tree.bin", "abcd", 4u) != 0) {
            return fail("hard_tree_setup2");
        }
        vfs_node_release(root);
        node = vfs_lookup(vfs, "/mnt/harden/tree.bin");
        if (node == 0 || node->ops == 0 || node->private == 0) {
            return fail("hard_tree_lookup2");
        }
        inode = (struct tmpfs_test_inode *)node->private;
        top = inode->root;
        if (top == 0 || top->slots[0] == 0) {
            return fail("hard_tree_shape2");
        }
        mid = (struct tmpfs_test_radix *)top->slots[0];
        if (mid->slots[0] == 0) {
            return fail("hard_tree_mid2");
        }
        leaf = (struct tmpfs_test_radix *)mid->slots[0];
        if (leaf->slots[0] == 0) {
            return fail("hard_tree_leaf2");
        }
        block = (struct tmpfs_test_block *)leaf->slots[0];
        saved_data = block->data;

        block->index = 1u;
        length = 0u;
        written = 0xFFFFFFFFu;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            length != 0u ||
            node->ops->write(node, 0u, "x", 1u, &written) == 0 ||
            written != 0u || node->ops->truncate(node, 0u) == 0 ||
            tmpfs_bytes_used(root) != 0u) {
            return fail("hard_tree_bad_index");
        }
        block->index = 0u;

        block->data = (uint8_t *)marker;
        length = 0u;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            length != 0u || node->ops->truncate(node, 0u) == 0) {
            return fail("hard_tree_bad_data");
        }
        block->data = saved_data;

        block->next = (struct tmpfs_test_block *)marker;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            node->ops->truncate(node, 0u) == 0) {
            return fail("hard_tree_bad_next");
        }
        block->next = 0;

        top->slots[0] = leaf;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            node->ops->truncate(node, 0u) == 0) {
            return fail("hard_tree_shifted_slot");
        }
        top->slots[0] = mid;

        top->slots[0] = top;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            node->ops->truncate(node, 0u) == 0) {
            return fail("hard_tree_cycle");
        }
        top->slots[0] = mid;

        inode->root = 0;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            node->ops->truncate(node, 0u) == 0) {
            return fail("hard_tree_null_root");
        }
        inode->root = top;

        node->private = (void *)marker;
        if (node->ops->remove(node) == 0 ||
            node->ops->read(node, 0u, buffer, 2u, &length) == 0 ||
            node->ops->truncate(node, 0u) == 0) {
            return fail("hard_tree_bad_inode_pointer");
        }
        node->private = (void *)inode;

        if (marker[0] != 0x1122334455667788ULL ||
            marker[3] != 0x8877665544332211ULL) {
            return fail("hard_tree_marker");
        }
        length = 0u;
        if (vfs_read_file(vfs, "/mnt/harden/tree.bin", buffer,
                          sizeof(buffer), &length) != 0 ||
            length != 4u || memcmp(buffer, "abcd", 4u) != 0) {
            return fail("hard_tree_restored");
        }
        vfs_node_release(node);
        if (vfs_unlink(vfs, "/mnt/harden/tree.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u) {
            return fail("hard_tree_cleanup");
        }
        checks += 1u;
        serial_puts("RBOS_L5_TMPFS_TREE_REJECT_OK\n");
    }

    {
        uint64_t marker[4] = {
            0x1122334455667788ULL, 0x99AABBCCDDEEFF00ULL,
            0x0F1E2D3C4B5A6978ULL, 0x8877665544332211ULL
        };
        struct vfs_node *fake_file;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/keep.bin", "abcd", 4u) != 0) {
            return fail("hard_release_setup");
        }
        vfs_node_release(root);
        for (uint32_t scenario = 0; scenario < 7u; ++scenario) {
            fake_file = vfs_node_create("fakefile", VFS_NODE_FILE, 0644u);
            if (fake_file == 0) {
                return fail("hard_release_alloc");
            }
            fake_file->ops = tmpfs_ops();
            fake_file->fs_data = root->fs_data;
            fake_file->size = 4u;
            fake_file->fs_accounted_size = 4u;
            fake_file->fs_quota_counted = 1u;
            if (scenario == 0u) {
                fake_file->private = (void *)marker;
            } else if (scenario == 1u) {
                fake_file->type = VFS_NODE_DEV;
                fake_file->private = (void *)marker;
            } else if (scenario == 2u) {
                fake_file->fs_accounted_size = 3u;
            } else if (scenario == 3u) {
                fake_file->fs_quota_counted = 0u;
            } else if (scenario == 4u) {
                fake_file->type = VFS_NODE_DIR;
                fake_file->size = 0u;
                fake_file->fs_accounted_size = 0u;
                fake_file->private = (void *)marker;
            } else if (scenario == 5u) {
                fake_file->type = (enum vfs_node_type)99;
            } else {
                fake_file->type = VFS_NODE_DIR;
                fake_file->size = 1u;
                fake_file->fs_accounted_size = 1u;
            }
            vfs_node_release(fake_file);
            if (marker[0] != 0x1122334455667788ULL ||
                marker[1] != 0x99AABBCCDDEEFF00ULL ||
                marker[2] != 0x0F1E2D3C4B5A6978ULL ||
                marker[3] != 0x8877665544332211ULL ||
                tmpfs_bytes_used(root) != 4u ||
                tmpfs_inodes_used(root) != 2u) {
                return fail("hard_release_fail_closed");
            }
        }
        if (vfs_unlink(vfs, "/mnt/harden/keep.bin") != 0 ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 1u) {
            return fail("hard_release_cleanup");
        }
        checks += 1u;
        serial_puts("RBOS_L5_TMPFS_ACCOUNTING_FAIL_CLOSED_OK\n");
        serial_puts("RBOS_L5_TMPFS_REMOVE_RELEASE_FAIL_CLOSED_OK\n");
    }

    {
        struct tmpfs_test_state *state;
        struct vfs_node *fake_file;
        uint64_t marker[4] = {
            0x1122334455667788ULL, 0x99AABBCCDDEEFF00ULL,
            0x0F1E2D3C4B5A6978ULL, 0x8877665544332211ULL
        };
        uint64_t max_before;
        uint64_t refs_before;
        uint64_t inodes_before;
        uint64_t bytes_before;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/keep-state.bin", "abcd",
                           4u) != 0) {
            return fail("hard_state_release_setup");
        }
        state = (struct tmpfs_test_state *)root->fs_data;
        if (state == 0) {
            return fail("hard_state_release_state");
        }
        max_before = state->max_bytes;
        refs_before = state->refs;
        inodes_before = state->inodes_used;
        bytes_before = state->bytes_used;
        state->max_bytes = 0u;
        fake_file = vfs_node_create("badstate", VFS_NODE_FILE, 0644u);
        if (fake_file == 0) {
            return fail("hard_state_release_alloc");
        }
        fake_file->ops = tmpfs_ops();
        fake_file->fs_data = state;
        fake_file->size = 4u;
        fake_file->fs_accounted_size = 4u;
        fake_file->fs_quota_counted = 1u;
        fake_file->private = (void *)marker;
        vfs_node_release(fake_file);
        if (state->max_bytes != 0u || state->refs != refs_before ||
            state->inodes_used != inodes_before ||
            state->bytes_used != bytes_before ||
            marker[0] != 0x1122334455667788ULL ||
            marker[1] != 0x99AABBCCDDEEFF00ULL ||
            marker[2] != 0x0F1E2D3C4B5A6978ULL ||
            marker[3] != 0x8877665544332211ULL) {
            return fail("hard_state_release_fail_closed");
        }
        state->max_bytes = max_before;
        vfs_node_release(root);
        checks += 1u;
    }

    {
        struct tmpfs_test_state *state;

        root = tmpfs_create_root_with_limits(4096u, 8u);
        if (root == 0 ||
            vfs_mount(vfs, "/mnt/harden", root, "tmpfs", 1,
                      tmpfs_ops()) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/keep1.bin", "aaaa", 4u) != 0 ||
            vfs_write_file(vfs, "/mnt/harden/keep2.bin", "bbbb", 4u) != 0) {
            return fail("hard_refcount_setup");
        }
        vfs_node_release(root);
        node = vfs_lookup(vfs, "/mnt/harden/keep1.bin");
        if (node == 0 ||
            vfs_unlink(vfs, "/mnt/harden/keep1.bin") != 0 ||
            tmpfs_bytes_used(root) != 8u ||
            tmpfs_inodes_used(root) != 3u) {
            return fail("hard_refcount_seed");
        }
        state = (struct tmpfs_test_state *)root->fs_data;
        if (state == 0 || state->refs != 3u ||
            state->inodes_used != 3u || state->bytes_used != 8u) {
            return fail("hard_refcount_invariants");
        }
        state->refs = 1u;
        vfs_node_release(node);
        if (state->refs != 1u || state->inodes_used != 3u ||
            state->bytes_used != 8u || root->fs_data != (void *)state ||
            tmpfs_bytes_used(root) != 0u ||
            tmpfs_inodes_used(root) != 0u) {
            return fail("hard_refcount_fail_closed");
        }
        if (vfs_unlink(vfs, "/mnt/harden/keep2.bin") == 0 ||
            vfs_read_file(vfs, "/mnt/harden/keep2.bin", buffer,
                          sizeof(buffer), &length) == 0 ||
            state->max_bytes != 4096u || state->refs != 1u) {
            return fail("hard_refcount_sibling_safe");
        }
        {
            uint64_t marker[4] = {
                0x1122334455667788ULL, 0x99AABBCCDDEEFF00ULL,
                0x0F1E2D3C4B5A6978ULL, 0x8877665544332211ULL
            };
            struct vfs_node *fake_file;

            fake_file = vfs_node_create("zeroref", VFS_NODE_FILE, 0644u);
            if (fake_file == 0) {
                return fail("hard_refcount_underflow_alloc");
            }
            fake_file->ops = tmpfs_ops();
            fake_file->fs_data = state;
            fake_file->size = 1u;
            fake_file->fs_accounted_size = 1u;
            fake_file->fs_quota_counted = 1u;
            fake_file->private = (void *)marker;
            vfs_node_release(fake_file);
            if (marker[0] != 0x1122334455667788ULL ||
                marker[1] != 0x99AABBCCDDEEFF00ULL ||
                marker[2] != 0x0F1E2D3C4B5A6978ULL ||
                marker[3] != 0x8877665544332211ULL ||
                state->refs != 1u || state->max_bytes != 4096u ||
                state->inodes_used != 3u || state->bytes_used != 8u) {
                return fail("hard_refcount_underflow_safe");
            }
        }
        {
            struct vfs_node *overflow =
                vfs_node_create("refovf", VFS_NODE_FILE, 0644u);

            if (overflow == 0) {
                return fail("hard_refcount_overflow_alloc");
            }
            overflow->refs = ~(uint32_t)0;
            vfs_node_retain(overflow);
            if (overflow->refs != ~(uint32_t)0) {
                return fail("hard_refcount_overflow_reject");
            }
            overflow->refs = 1u;
            vfs_node_release(overflow);
        }
        checks += 2u;
        serial_puts("RBOS_L5_TMPFS_REFCOUNT_FAIL_CLOSED_OK\n");
    }

    serial_puts("RBOS_L5_TMPFS_VFS_HARDENING_OK CHECKS=");
    {
        char decimal[12];
        uint32_t value = checks;
        size_t pos = sizeof(decimal);

        decimal[--pos] = '\0';
        do {
            decimal[--pos] = (char)('0' + (value % 10u));
            value /= 10u;
        } while (value != 0u && pos > 0u);
        serial_puts(decimal + pos);
    }
    serial_puts("\n");
    return 0;
}

int fs_selftest(void)
{
    struct vfs vfs;

    vfs_init(&vfs, "rbos");

    if (test_ramfs(&vfs) != 0) {
        return -1;
    }
    if (test_tmpfs(&vfs) != 0) {
        return -1;
    }
    if (test_tmpfs_adversarial(&vfs) != 0) {
        return -1;
    }
    if (test_vfs_paths(&vfs) != 0) {
        return -1;
    }
    if (test_vfs_mount_replacement(&vfs) != 0) {
        return -1;
    }
    if (test_vfs_hardening(&vfs) != 0) {
        return -1;
    }
    if (test_devfs(&vfs) != 0) {
        return -1;
    }
    if (test_procfs(&vfs) != 0) {
        return -1;
    }
    if (test_sysfs(&vfs) != 0) {
        return -1;
    }
    if (test_tarfs(&vfs) != 0) {
        return -1;
    }
    if (test_ext2(&vfs) != 0) {
        return -1;
    }

    serial_puts("RBOS_L5_PROC_SYSFS_OK\n");

    serial_puts("RBOS_L5_VFS_MOUNT_OK MOUNTS=");
    serial_write_hex(vfs.stats.mounts);
    serial_puts("\n");

    if (ext2_ready() != 0) {
        serial_puts("RBOS_L5_SIMPLEFS_SKIP_EXT2\n");
    } else if (test_simplefs(&vfs) != 0) {
        return -1;
    }

    serial_puts("RBOS_L5_BOOT_OK\n");
    serial_flush();

    return 0;
}
