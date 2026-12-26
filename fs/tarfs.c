#include "tarfs.h"

#include "memutil.h"
#include "vfs_internal.h"

#define TAR_BLOCK_SIZE 512u
#define TAR_NAME_SIZE 100u
#define TAR_PREFIX_SIZE 155u
#define TAR_MAX_FILE_BYTES (128u * 1024u)

static int tarfs_write(struct vfs_node *node, uint64_t offset,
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

static int tarfs_truncate(struct vfs_node *node, uint64_t size)
{
    (void)node;
    (void)size;
    return -1;
}

static int tarfs_remove(struct vfs_node *node)
{
    (void)node;
    return -1;
}

static const struct vfs_ops tarfs_file_ops = {
    vfs_node_read_data_unchecked,
    tarfs_write,
    tarfs_truncate,
    tarfs_remove,
    0,
    0,
    0,
    0,
    0
};

const struct vfs_ops *tarfs_ops(void)
{
    return &tarfs_file_ops;
}

static int parse_octal(const uint8_t *field, size_t length, uint32_t *out)
{
    uint32_t value = 0;
    int seen = 0;

    if (field == 0 || out == 0) {
        return -1;
    }

    for (size_t index = 0; index < length; ++index) {
        uint8_t byte = field[index];

        if (byte == 0 || byte == ' ') {
            if (seen) {
                break;
            }
            continue;
        }
        if (byte < '0' || byte > '7') {
            return -1;
        }
        if (value > (0xFFFFFFFFu >> 3)) {
            return -1;
        }
        value = (value << 3) | (uint32_t)(byte - '0');
        seen = 1;
    }

    if (seen == 0) {
        return -1;
    }

    *out = value;
    return 0;
}

static int header_checksum_ok(const uint8_t *header)
{
    uint32_t stored = 0;
    uint32_t computed = 0;

    if (parse_octal(header + 148, 8, &stored) != 0) {
        return 0;
    }

    for (uint32_t index = 0; index < TAR_BLOCK_SIZE; ++index) {
        uint8_t byte = header[index];

        if (index >= 148 && index < 156) {
            byte = ' ';
        }
        computed += byte;
    }

    return computed == stored;
}

static int header_is_zero(const uint8_t *header)
{
    for (uint32_t index = 0; index < TAR_BLOCK_SIZE; ++index) {
        if (header[index] != 0) {
            return 0;
        }
    }

    return 1;
}

static void build_name(const uint8_t *header, char *out, size_t capacity)
{
    size_t name_length = 0;
    size_t prefix_length = 0;
    size_t output = 0;

    while (name_length < TAR_NAME_SIZE && header[name_length] != '\0') {
        ++name_length;
    }
    while (prefix_length < TAR_PREFIX_SIZE &&
           header[345 + prefix_length] != '\0') {
        ++prefix_length;
    }

    if (prefix_length > 0) {
        for (size_t index = 0; index < prefix_length && output + 1 < capacity;
             ++index) {
            out[output++] = (char)header[345 + index];
        }
        if (output + 1 < capacity) {
            out[output++] = '/';
        }
    }

    for (size_t index = 0; index < name_length && output + 1 < capacity;
         ++index) {
        out[output++] = (char)header[index];
    }
    out[output] = '\0';
}

static int ensure_directory(struct vfs_node *root, const char *path)
{
    char normalized[VFS_PATH_MAX];
    char current[VFS_PATH_MAX];
    struct vfs_node *cursor = root;
    int cursor_owned = 0;
    size_t index = 0;
    size_t output = 1;

    if (vfs_normalize_path(path, normalized) != 0) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return 0;
    }

    current[0] = '/';
    current[1] = '\0';

    while (normalized[index] != '\0') {
        size_t start;
        size_t length;
        char segment[VFS_NAME_MAX];
        struct vfs_node *child;

        while (normalized[index] == '/') {
            ++index;
        }
        if (normalized[index] == '\0') {
            break;
        }

        start = index;
        while (normalized[index] != '\0' && normalized[index] != '/') {
            ++index;
        }
        length = index - start;
        if (length >= VFS_NAME_MAX) {
            if (cursor_owned != 0) {
                vfs_node_release(cursor);
            }
            return -1;
        }
        memcpy(segment, normalized + start, length);
        segment[length] = '\0';

        child = vfs_node_find_child(cursor, segment);
        if (child == 0) {
            if (output + length + 1 >= VFS_PATH_MAX) {
                if (cursor_owned != 0) {
                    vfs_node_release(cursor);
                }
                return -1;
            }
            if (output > 1) {
                current[output++] = '/';
            }
            memcpy(current + output, segment, length);
            output += length;
            current[output] = '\0';

            child = vfs_node_create(segment, VFS_NODE_DIR, 0755u);
            if (child == 0) {
                if (cursor_owned != 0) {
                    vfs_node_release(cursor);
                }
                return -1;
            }
            child->ops = &tarfs_file_ops;
            if (vfs_node_add_child(cursor, child) != 0) {
                vfs_node_release(child);
                if (cursor_owned != 0) {
                    vfs_node_release(cursor);
                }
                return -1;
            }
            /* The directory tree now owns the creation reference. */
            if (cursor_owned != 0) {
                vfs_node_release(cursor);
            }
            cursor_owned = 0;
            cursor = child;
        } else {
            if (child->type != VFS_NODE_DIR) {
                vfs_node_release(child);
                if (cursor_owned != 0) {
                    vfs_node_release(cursor);
                }
                return -1;
            }
            if (cursor_owned != 0) {
                vfs_node_release(cursor);
            }
            cursor = child;
            cursor_owned = 1;
        }
    }

    if (cursor_owned != 0) {
        vfs_node_release(cursor);
    }
    return 0;
}

static int add_regular_file(struct vfs_node *root, const char *path,
                            const uint8_t *data, uint32_t size)
{
    char normalized[VFS_PATH_MAX];
    char parent_path[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    struct vfs_node *parent;
    struct vfs_node *existing;
    struct vfs_node *node;

    if (size > TAR_MAX_FILE_BYTES) {
        return -1;
    }
    if (vfs_normalize_path(path, normalized) != 0) {
        return -1;
    }
    if (vfs_path_split(normalized, parent_path, name) != 0) {
        return -1;
    }
    if (ensure_directory(root, parent_path) != 0) {
        return -1;
    }

    parent = vfs_node_lookup(root, parent_path);
    if (parent == 0 || parent->type != VFS_NODE_DIR) {
        vfs_node_release(parent);
        return -1;
    }
    existing = vfs_node_find_child(parent, name);
    if (existing != 0) {
        vfs_node_release(existing);
        vfs_node_release(parent);
        return -1;
    }

    node = vfs_node_create(name, VFS_NODE_FILE, 0644u);
    if (node == 0) {
        vfs_node_release(parent);
        return -1;
    }
    if (size > 0 && vfs_node_set_data(node, data, size) != 0) {
        vfs_node_release(node);
        vfs_node_release(parent);
        return -1;
    }
    node->ops = &tarfs_file_ops;
    if (vfs_node_add_child(parent, node) != 0) {
        vfs_node_release(node);
        vfs_node_release(parent);
        return -1;
    }
    vfs_node_release(parent);
    return 0;
}

static int parse_archive(const uint8_t *blob, uint32_t length,
                         struct vfs_node *root, uint32_t *out_files)
{
    uint32_t offset = 0;
    uint32_t files = 0;

    while (offset + TAR_BLOCK_SIZE <= length) {
        const uint8_t *header = blob + offset;
        uint32_t size = 0;
        uint8_t type;
        char name[VFS_PATH_MAX];

        if (header_is_zero(header)) {
            break;
        }
        if (memcmp(header + 257, "ustar", 5) != 0) {
            return -1;
        }
        if (!header_checksum_ok(header)) {
            return -1;
        }
        if (parse_octal(header + 124, 12, &size) != 0) {
            return -1;
        }
        if (size > TAR_MAX_FILE_BYTES) {
            return -1;
        }
        if (offset + TAR_BLOCK_SIZE + size > length) {
            return -1;
        }

        type = header[156];
        build_name(header, name, sizeof(name));

        if (type == '5') {
            if (ensure_directory(root, name) != 0) {
                return -1;
            }
        } else if (type == '0' || type == 0) {
            if (add_regular_file(root, name, header + TAR_BLOCK_SIZE, size) !=
                0) {
                return -1;
            }
            ++files;
        }

        offset += TAR_BLOCK_SIZE;
        offset += (size + TAR_BLOCK_SIZE - 1u) & ~(TAR_BLOCK_SIZE - 1u);
    }

    if (out_files != 0) {
        *out_files = files;
    }

    return files > 0 ? 0 : -1;
}

struct vfs_node *tarfs_create(const uint8_t *blob, uint32_t length)
{
    struct vfs_node *root;

    if (blob == 0 || length == 0) {
        return 0;
    }

    root = vfs_node_create_root("/", VFS_NODE_DIR, 0755u);
    if (root == 0) {
        return 0;
    }
    root->ops = &tarfs_file_ops;

    if (parse_archive(blob, length, root, 0) != 0) {
        vfs_node_release(root);
        return 0;
    }

    return root;
}

int tarfs_verify(const uint8_t *blob, uint32_t length, uint32_t *out_files)
{
    struct vfs_node *root;
    uint32_t files = 0;

    if (blob == 0 || length == 0) {
        return -1;
    }

    root = vfs_node_create_root("/", VFS_NODE_DIR, 0755u);
    if (root == 0) {
        return -1;
    }

    if (parse_archive(blob, length, root, &files) != 0) {
        vfs_node_release(root);
        return -1;
    }
    vfs_node_release(root);

    if (out_files != 0) {
        *out_files = files;
    }

    return 0;
}
