#ifndef RBOS_FS_VFS_H
#define RBOS_FS_VFS_H

#include <stdint.h>
#include <stddef.h>

#define VFS_NAME_MAX 64
#define VFS_PATH_MAX 256
#define VFS_MAX_MOUNTS 16
#define VFS_MAX_FDS 16
#define VFS_MAX_SEGMENTS 32
#define VFS_MAX_DIR_ENTRIES 256
#define VFS_MOUNT_TYPE_MAX 32
#define VFS_MAX_FILE_BYTES 0x7FFFFFFFULL

enum vfs_node_type {
    VFS_NODE_DIR = 1,
    VFS_NODE_FILE = 2,
    VFS_NODE_DEV = 3
};

enum vfs_open_flags {
    VFS_O_READ = 0,
    VFS_O_WRITE = 1,
    VFS_O_RDWR = 2,
    VFS_O_ACCESS_MASK = 3,
    VFS_O_APPEND = 4
};

#define VFS_O_WRITE_APPEND ((uint32_t)(VFS_O_WRITE | VFS_O_APPEND))
#define VFS_O_RDWR_APPEND ((uint32_t)(VFS_O_RDWR | VFS_O_APPEND))

struct vfs_node;

struct vfs_ops {
    int (*read)(struct vfs_node *node, uint64_t offset, void *buffer,
                uint32_t length, uint32_t *out_length);
    int (*write)(struct vfs_node *node, uint64_t offset, const void *buffer,
                 uint32_t length, uint32_t *out_length);
    int (*truncate)(struct vfs_node *node, uint64_t size);
    int (*remove)(struct vfs_node *node);
    int (*lookup)(struct vfs_node *directory, const char *name);
    int (*readdir)(struct vfs_node *directory);
    void (*retain)(struct vfs_node *node);
    void (*release)(struct vfs_node *node);
    int (*reserve_node)(struct vfs_node *fs_root);
};

struct vfs_node {
    char name[VFS_NAME_MAX];
    enum vfs_node_type type;
    uint32_t mode;
    uint64_t size;
    uint8_t *data;
    uint32_t capacity;
    struct vfs_node *parent;
    struct vfs_node *first_child;
    struct vfs_node *next_sibling;
    const struct vfs_ops *ops;
    void *private;
    void *fs_data;
    uint32_t refs;
    uint64_t fs_accounted_size;
    uint8_t fs_quota_counted;
    uint8_t root_node;
    uint8_t fs_registered;
    uint8_t fs_detached;
    uint32_t fs_visit_epoch;
    struct vfs_node *fs_next;
    struct vfs_node *fs_prev;
    struct vfs_node *fs_detached_next;
    struct vfs_node *fs_detached_prev;
};

struct vfs_mount {
    int used;
    int writable;
    char path[VFS_PATH_MAX];
    char type[VFS_MOUNT_TYPE_MAX];
    const struct vfs_ops *ops;
    struct vfs_node *root;
};

struct vfs_fd {
    int used;
    char path[VFS_PATH_MAX];
    uint32_t flags;
    uint64_t offset;
    struct vfs_node *node;
};

struct vfs_stats {
    uint32_t opens;
    uint32_t reads;
    uint32_t writes;
    uint32_t closes;
    uint32_t mounts;
    uint32_t creates;
    uint32_t mkdirs;
    uint32_t unlinks;
};

struct vfs_dirent {
    char name[VFS_NAME_MAX];
    enum vfs_node_type type;
    uint64_t size;
};

struct vfs_stat {
    enum vfs_node_type type;
    uint32_t mode;
    uint64_t size;
};

struct vfs {
    char name[16];
    struct vfs_node *root;
    struct vfs_mount mounts[VFS_MAX_MOUNTS];
    struct vfs_fd fds[VFS_MAX_FDS];
    uint32_t next_inode;
    struct vfs_stats stats;
};

int vfs_normalize_path(const char *path, char *out);
int vfs_normalize_path_len(const char *path, size_t length, char *out);
uint64_t vfs_lock_state(void);
void vfs_unlock_state(uint64_t flags);
struct vfs_lock_guard {
    uint64_t flags;
};
static inline void vfs_lock_guard_release(struct vfs_lock_guard *guard)
{
    if (guard != 0) {
        vfs_unlock_state(guard->flags);
    }
}
#define VFS_LOCK_GUARD()                                                     \
    struct vfs_lock_guard vfs_guard                                          \
        __attribute__((cleanup(vfs_lock_guard_release))) = {                \
            vfs_lock_state()                                                 \
        }
int vfs_path_split(const char *path, char *parent, char *name);
size_t vfs_strlen(const char *text);
int vfs_streq(const char *left, const char *right);

void vfs_init(struct vfs *vfs, const char *name);
struct vfs_node *vfs_root(struct vfs *vfs);

struct vfs_node *vfs_node_create(const char *name, enum vfs_node_type type,
                                 uint32_t mode);
struct vfs_node *vfs_node_create_root(const char *name,
                                      enum vfs_node_type type,
                                      uint32_t mode);
void vfs_node_retain(struct vfs_node *node);
void vfs_node_release(struct vfs_node *node);
int vfs_node_add_child(struct vfs_node *parent, struct vfs_node *child);
struct vfs_node *vfs_node_find_child(struct vfs_node *parent,
                                     const char *name);
struct vfs_node *vfs_node_lookup(struct vfs_node *root, const char *path);
int vfs_node_set_data(struct vfs_node *node, const void *data, uint32_t length);
int vfs_node_read_data(struct vfs_node *node, uint64_t offset, void *buffer,
                       uint32_t length, uint32_t *out_length);
int vfs_node_write_data(struct vfs_node *node, uint64_t offset,
                        const void *buffer, uint32_t length,
                        uint32_t *out_length);
int vfs_node_truncate_data(struct vfs_node *node, uint64_t size);

int vfs_mount(struct vfs *vfs, const char *path, struct vfs_node *root,
              const char *type, int writable, const struct vfs_ops *ops);
int vfs_mounted(struct vfs *vfs, const char *path);
struct vfs_node *vfs_lookup(struct vfs *vfs, const char *path);
int vfs_mkdir(struct vfs *vfs, const char *path, uint32_t mode);
int vfs_mkdir_p(struct vfs *vfs, const char *path, uint32_t mode);
int vfs_create(struct vfs *vfs, const char *path, uint32_t mode);
int vfs_write_file(struct vfs *vfs, const char *path, const void *data,
                   uint32_t length);
int vfs_read_file(struct vfs *vfs, const char *path, void *buffer,
                  uint32_t capacity, uint32_t *out_length);
int vfs_list(struct vfs *vfs, const char *path, struct vfs_dirent *entries,
             uint32_t capacity, uint32_t *out_count);
int vfs_unlink(struct vfs *vfs, const char *path);
int vfs_stat(struct vfs *vfs, const char *path, struct vfs_stat *out);

int vfs_open(struct vfs *vfs, const char *path, uint32_t flags, int *out_fd);
int vfs_close(struct vfs *vfs, int fd);
int vfs_read_fd(struct vfs *vfs, int fd, void *buffer, uint32_t length,
                uint32_t *out_length);
int vfs_write_fd(struct vfs *vfs, int fd, const void *buffer, uint32_t length,
                 uint32_t *out_length);
int vfs_seek(struct vfs *vfs, int fd, uint64_t offset);

#endif
