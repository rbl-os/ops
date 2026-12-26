#include "tmpfs.h"
#include "vfs_internal.h"

#include "heap.h"
#include "memutil.h"

#define TMPFS_MAX_FILE_BYTES TMPFS_MAX_BYTES_LIMIT
#define TMPFS_BLOCK_SIZE 4096u
#define TMPFS_RADIX_SLOTS 64u
#define TMPFS_RADIX_MASK (TMPFS_RADIX_SLOTS - 1u)
#define TMPFS_RADIX_SHIFT 6u
#define TMPFS_RADIX_ROOT_SHIFT 12u
#define TMPFS_HEAP_RESERVE (32u * 1024u)
#define TMPFS_VALIDATE_MAX_BLOCKS 8192u
#define TMPFS_VALIDATE_MAX_DEPTH 128u

struct tmpfs_block {
    uint64_t index;
    uint8_t *data;
    struct tmpfs_block *next;
    uint64_t owner_id;
};

struct tmpfs_radix {
    void *slots[TMPFS_RADIX_SLOTS];
    uint64_t owner_id;
    uint64_t base_index;
    uint32_t level;
    uint32_t reserved;
};

struct tmpfs_inode {
    struct tmpfs_radix *root;
    uint64_t owner_id;
    uint64_t inode_id;
};

struct tmpfs_state {
    uint64_t max_bytes;
    uint64_t bytes_used;
    uint64_t bytes_peak;
    uint64_t max_inodes;
    uint64_t inodes_used;
    uint64_t physical_blocks;
    uint64_t physical_bytes;
    uint64_t refs;
    uint64_t owner_id;
    struct vfs_node *root;
};

static uint64_t tmpfs_owner_serial;

static uint64_t tmpfs_next_owner_id(void)
{
    tmpfs_owner_serial++;
    if (tmpfs_owner_serial == 0 ||
        tmpfs_owner_serial == ~(uint64_t)0) {
        tmpfs_owner_serial = 1;
    }
    return tmpfs_owner_serial;
}

static uint64_t tmpfs_physical_limit(void)
{
    uint64_t max_blocks =
        (TMPFS_MAX_FILE_BYTES / TMPFS_BLOCK_SIZE) +
        TMPFS_MAX_INODES_LIMIT;

    return TMPFS_MAX_FILE_BYTES +
           max_blocks * (TMPFS_BLOCK_SIZE + sizeof(struct tmpfs_block)) +
           (max_blocks + 3u * TMPFS_MAX_INODES_LIMIT) *
               sizeof(struct tmpfs_radix) +
           TMPFS_MAX_INODES_LIMIT * sizeof(struct tmpfs_inode);
}

static int tmpfs_physical_can_add(struct tmpfs_state *state, uint64_t bytes,
                                  uint64_t blocks)
{
    uint64_t limit;

    if (state == 0) {
        return 0;
    }
    limit = tmpfs_physical_limit();
    if (blocks > ~(uint64_t)0 - state->physical_blocks ||
        bytes > ~(uint64_t)0 - state->physical_bytes) {
        return 0;
    }
    if (state->physical_blocks + blocks >
        (UINT64_MAX - state->physical_bytes) / TMPFS_BLOCK_SIZE) {
        return 0;
    }
    if (state->physical_bytes + bytes > limit) {
        return 0;
    }
    if ((state->physical_blocks + blocks) * TMPFS_BLOCK_SIZE >
        state->physical_bytes + bytes) {
        return 0;
    }
    if (bytes > (uint64_t)(~(size_t)0) ||
        heap_free_space() < (size_t)bytes + TMPFS_HEAP_RESERVE) {
        return 0;
    }
    return 1;
}

static void tmpfs_physical_add(struct tmpfs_state *state, uint64_t bytes,
                               uint64_t blocks)
{
    if (state == 0) {
        return;
    }
    if (blocks > ~(uint64_t)0 - state->physical_blocks) {
        state->physical_blocks = ~(uint64_t)0;
    } else {
        state->physical_blocks += blocks;
    }
    if (bytes > ~(uint64_t)0 - state->physical_bytes) {
        state->physical_bytes = ~(uint64_t)0;
    } else {
        state->physical_bytes += bytes;
    }
}

static void tmpfs_physical_sub(struct tmpfs_state *state, uint64_t bytes,
                               uint64_t blocks)
{
    if (state == 0) {
        return;
    }
    state->physical_blocks =
        state->physical_blocks >= blocks ? state->physical_blocks - blocks
                                         : 0;
    state->physical_bytes =
        state->physical_bytes >= bytes ? state->physical_bytes - bytes : 0;
}

static struct tmpfs_state *tmpfs_state_of(struct vfs_node *node)
{
    if (node == 0) {
        return 0;
    }

    return (struct tmpfs_state *)node->fs_data;
}

static int tmpfs_state_sane_mode(struct tmpfs_state *state,
                                 int allow_pending_ref)
{
    if (state == 0 ||
        heap_pointer_valid(state, sizeof(*state)) == 0) {
        return 0;
    }
    if (state->owner_id == 0 ||
        (state->root != 0 &&
         heap_pointer_valid(state->root, sizeof(struct vfs_node)) == 0)) {
        return 0;
    }
    if (state->max_bytes == 0 ||
        state->max_bytes > TMPFS_MAX_BYTES_LIMIT) {
        return 0;
    }
    if (state->max_inodes == 0 ||
        state->max_inodes > TMPFS_MAX_INODES_LIMIT) {
        return 0;
    }
    if (state->bytes_used > state->max_bytes ||
        state->bytes_peak < state->bytes_used ||
        state->bytes_peak > state->max_bytes) {
        return 0;
    }
    if (state->inodes_used < 1 || state->inodes_used > state->max_inodes) {
        return 0;
    }
    if (state->refs == 0 || state->refs == ~(uint64_t)0 ||
        (allow_pending_ref != 0
             ? state->refs + 1u < state->inodes_used
             : state->refs < state->inodes_used)) {
        return 0;
    }
    if (state->physical_blocks > ~(uint64_t)0 / TMPFS_BLOCK_SIZE ||
        state->physical_blocks > TMPFS_VALIDATE_MAX_BLOCKS ||
        state->physical_bytes > tmpfs_physical_limit()) {
        return 0;
    }
    if (state->physical_blocks * TMPFS_BLOCK_SIZE > state->physical_bytes) {
        return 0;
    }
    return 1;
}

static int tmpfs_state_sane(struct tmpfs_state *state)
{
    return tmpfs_state_sane_mode(state, 0);
}

struct tmpfs_validate_ctx {
    struct tmpfs_state *state;
    struct vfs_node **nodes;
    void **inodes;
    void **blocks;
    void **data;
    uint32_t node_cap;
    uint32_t inode_cap;
    uint32_t block_cap;
    uint32_t data_cap;
    uint32_t nodes_seen;
    uint32_t inodes_seen;
    uint32_t blocks_seen;
    uint32_t data_seen;
    uint64_t bytes_seen;
    uint64_t inodes_count;
    uint64_t physical_blocks_seen;
    uint64_t physical_bytes_seen;
};

static void tmpfs_validate_free(struct tmpfs_validate_ctx *ctx)
{
    if (ctx->nodes != 0) {
        kfree(ctx->nodes);
    }
    if (ctx->inodes != 0) {
        kfree(ctx->inodes);
    }
    if (ctx->blocks != 0) {
        kfree(ctx->blocks);
    }
    if (ctx->data != 0) {
        kfree(ctx->data);
    }
    memset(ctx, 0, sizeof(*ctx));
}

static int tmpfs_validate_init(struct tmpfs_validate_ctx *ctx,
                               struct tmpfs_state *state)
{
    size_t node_bytes;
    size_t block_bytes;

    memset(ctx, 0, sizeof(*ctx));
    ctx->state = state;
    if (state->physical_blocks > TMPFS_VALIDATE_MAX_BLOCKS) {
        return -1;
    }
    ctx->node_cap = (uint32_t)state->inodes_used;
    ctx->inode_cap = ctx->node_cap;
    ctx->block_cap = (uint32_t)state->physical_blocks;
    ctx->data_cap = ctx->block_cap;
    node_bytes = (size_t)ctx->node_cap * sizeof(void *);
    block_bytes = (size_t)ctx->block_cap * sizeof(void *);
    ctx->nodes = (struct vfs_node **)kzalloc(node_bytes);
    ctx->inodes = (void **)kzalloc(node_bytes);
    if (ctx->block_cap > 0) {
        ctx->blocks = (void **)kzalloc(block_bytes);
        ctx->data = (void **)kzalloc(block_bytes);
    }
    if (ctx->nodes == 0 || ctx->inodes == 0 ||
        (ctx->block_cap > 0 && (ctx->blocks == 0 || ctx->data == 0))) {
        tmpfs_validate_free(ctx);
        return -1;
    }
    return 0;
}

static int tmpfs_seen_record(void **array, uint32_t capacity,
                             uint32_t *count, void *pointer)
{
    uint32_t index;

    for (index = 0; index < *count; ++index) {
        if (array[index] == pointer) {
            return 1;
        }
    }
    if (*count >= capacity) {
        return -1;
    }
    array[(*count)++] = pointer;
    return 0;
}

static int tmpfs_node_fields_valid(struct tmpfs_state *state,
                                   struct vfs_node *node)
{
    if (node == 0 || heap_pointer_valid(node, sizeof(*node)) == 0) {
        return 0;
    }
    if (node->type != VFS_NODE_DIR && node->type != VFS_NODE_FILE &&
        node->type != VFS_NODE_DEV) {
        return 0;
    }
    if (node->fs_quota_counted != 1u) {
        return 0;
    }
    if (node->type == VFS_NODE_DIR) {
        if (node->size != 0 || node->fs_accounted_size != 0 ||
            node->private != 0) {
            return 0;
        }
    } else {
        if (node->size > TMPFS_MAX_FILE_BYTES ||
            node->fs_accounted_size != node->size) {
            return 0;
        }
        if (node->fs_accounted_size > state->bytes_used) {
            return 0;
        }
        if (node->type == VFS_NODE_DEV && node->private != 0) {
            return 0;
        }
    }
    return 1;
}

static struct tmpfs_inode *tmpfs_inode_of(struct vfs_node *node)
{
    if (node == 0 || node->type != VFS_NODE_FILE ||
        heap_pointer_valid(node->private, sizeof(struct tmpfs_inode)) == 0) {
        return 0;
    }
    return (struct tmpfs_inode *)node->private;
}

static int tmpfs_radix_valid_ctx(struct tmpfs_validate_ctx *ctx,
                                 struct tmpfs_radix *node, int shift,
                                 uint64_t base_index, uint64_t max_blocks,
                                 uint64_t owner_id, uint64_t *block_count)
{
    uint32_t slot;
    uint32_t entries = 0;
    struct tmpfs_state *state = ctx->state;

    if (node == 0 ||
        heap_pointer_valid(node, sizeof(*node)) == 0 ||
        node->owner_id != owner_id ||
        node->base_index != base_index ||
        node->level != (uint32_t)(shift >= 0 ? shift : 0)) {
        return 0;
    }
    if (ctx->physical_bytes_seen >
            ~(uint64_t)0 - sizeof(struct tmpfs_radix)) {
        return 0;
    }
    ctx->physical_bytes_seen += sizeof(struct tmpfs_radix);
    if (ctx->physical_bytes_seen > state->physical_bytes) {
        return 0;
    }
    for (slot = 0; slot < TMPFS_RADIX_SLOTS; ++slot) {
        void *entry = node->slots[slot];
        uint64_t index;

        if (entry == 0) {
            continue;
        }
        index = base_index +
                ((uint64_t)slot << (unsigned)(shift >= 0 ? shift : 0));
        if (index >= max_blocks) {
            return 0;
        }
        if (shift == 0) {
            struct tmpfs_block *block = (struct tmpfs_block *)entry;

            if (heap_pointer_valid(block, sizeof(*block)) == 0 ||
                block->owner_id != owner_id ||
                block->index != index || block->data == 0 ||
                block->next != 0 ||
                heap_pointer_valid(block->data, TMPFS_BLOCK_SIZE) == 0) {
                return 0;
            }
            if (tmpfs_seen_record(ctx->blocks, ctx->block_cap,
                                  &ctx->blocks_seen, block) != 0 ||
                tmpfs_seen_record(ctx->data, ctx->data_cap,
                                  &ctx->data_seen, block->data) != 0) {
                return 0;
            }
            if (ctx->physical_blocks_seen == ~(uint64_t)0 ||
                ctx->physical_bytes_seen >
                    ~(uint64_t)0 -
                        (sizeof(struct tmpfs_block) + TMPFS_BLOCK_SIZE)) {
                return 0;
            }
            ctx->physical_blocks_seen++;
            ctx->physical_bytes_seen +=
                sizeof(struct tmpfs_block) + TMPFS_BLOCK_SIZE;
            if (ctx->physical_blocks_seen > state->physical_blocks ||
                ctx->physical_bytes_seen > state->physical_bytes) {
                return 0;
            }
            (*block_count)++;
            if (*block_count > max_blocks) {
                return 0;
            }
        } else if (shift < (int)TMPFS_RADIX_SHIFT ||
                   tmpfs_radix_valid_ctx(
                       ctx, (struct tmpfs_radix *)entry,
                       shift - (int)TMPFS_RADIX_SHIFT, index,
                       max_blocks, owner_id, block_count) == 0) {
            return 0;
        }
        entries++;
    }
    return entries != 0 ? 1 : 0;
}

static int tmpfs_inode_valid_ctx(struct tmpfs_validate_ctx *ctx,
                                 struct tmpfs_inode *inode, uint64_t size)
{
    uint64_t max_blocks;
    uint64_t block_count = 0;
    struct tmpfs_state *state = ctx->state;

    if (inode == 0 ||
        heap_pointer_valid(inode, sizeof(*inode)) == 0 ||
        inode->owner_id != state->owner_id ||
        inode->inode_id == 0 ||
        inode->root == 0 || size > TMPFS_MAX_FILE_BYTES) {
        return 0;
    }
    if (ctx->physical_bytes_seen >
        ~(uint64_t)0 - sizeof(struct tmpfs_inode)) {
        return 0;
    }
    ctx->physical_bytes_seen += sizeof(struct tmpfs_inode);
    if (ctx->physical_bytes_seen > state->physical_bytes) {
        return 0;
    }
    max_blocks = (size + TMPFS_BLOCK_SIZE - 1u) / TMPFS_BLOCK_SIZE;
    if (max_blocks == 0) {
        return 0;
    }
    if (tmpfs_radix_valid_ctx(ctx, inode->root,
                              (int)TMPFS_RADIX_ROOT_SHIFT, 0,
                              max_blocks, inode->inode_id,
                              &block_count) == 0) {
        return 0;
    }
    return block_count <= max_blocks ? 1 : 0;
}

static int tmpfs_validate_node(struct tmpfs_validate_ctx *ctx,
                               struct vfs_node *node,
                               struct vfs_node *parent, uint32_t depth)
{
    uint64_t accounted;
    struct vfs_node *child;
    uint32_t child_guard = 0;

    if (depth > TMPFS_VALIDATE_MAX_DEPTH ||
        tmpfs_node_fields_valid(ctx->state, node) == 0 ||
        node->fs_data != ctx->state) {
        return 0;
    }
    if (parent != 0 && node->parent != parent) {
        return 0;
    }
    if (parent == 0 && node->parent != 0) {
        return 0;
    }
    if (tmpfs_seen_record((void **)ctx->nodes, ctx->node_cap,
                          &ctx->nodes_seen, node) != 0) {
        return 0;
    }
    if (node->type == VFS_NODE_FILE && node->private != 0) {
        if (tmpfs_seen_record(ctx->inodes, ctx->inode_cap,
                              &ctx->inodes_seen, node->private) != 0 ||
            tmpfs_inode_valid_ctx(ctx,
                                  (struct tmpfs_inode *)node->private,
                                  node->size) == 0) {
            return 0;
        }
    }
    accounted = node->fs_accounted_size;
    if (ctx->inodes_count >= ctx->state->inodes_used ||
        accounted > ctx->state->bytes_used - ctx->bytes_seen) {
        return 0;
    }
    ctx->inodes_count++;
    ctx->bytes_seen += accounted;
    for (child = node->first_child; child != 0;
         child = child->next_sibling) {
        if (++child_guard > ctx->node_cap) {
            return 0;
        }
        if (child->parent != node ||
            tmpfs_validate_node(ctx, child, node, depth + 1u) == 0) {
            return 0;
        }
    }
    return 1;
}

static int tmpfs_state_valid_mode(struct tmpfs_state *state,
                                  struct vfs_node *node,
                                  int allow_pending_ref)
{
    struct tmpfs_validate_ctx ctx;
    struct vfs_node *root;
    int target_in_tree = 0;

    if (tmpfs_state_sane_mode(state, allow_pending_ref) == 0) {
        return 0;
    }
    root = state->root;
    if (tmpfs_validate_init(&ctx, state) != 0) {
        return 0;
    }
    if (root != 0) {
        if (root->type != VFS_NODE_DIR ||
            tmpfs_validate_node(&ctx, root, 0, 0) == 0) {
            tmpfs_validate_free(&ctx);
            return 0;
        }
        if (ctx.inodes_count > state->inodes_used ||
            ctx.bytes_seen > state->bytes_used ||
            ctx.physical_blocks_seen > state->physical_blocks ||
            ctx.physical_bytes_seen > state->physical_bytes) {
            tmpfs_validate_free(&ctx);
            return 0;
        }
        if (ctx.inodes_count == state->inodes_used &&
            (ctx.bytes_seen != state->bytes_used ||
             ctx.physical_blocks_seen != state->physical_blocks ||
             ctx.physical_bytes_seen != state->physical_bytes)) {
            tmpfs_validate_free(&ctx);
            return 0;
        }
    }
    if (node != 0) {
        uint32_t index;

        for (index = 0; index < ctx.nodes_seen; ++index) {
            if (ctx.nodes[index] == node) {
                target_in_tree = 1;
                break;
            }
        }
        if (target_in_tree == 0) {
            if (node->fs_data != state ||
                tmpfs_node_fields_valid(state, node) == 0 ||
                ctx.inodes_count >= state->inodes_used ||
                node->fs_accounted_size >
                    state->bytes_used - ctx.bytes_seen) {
                tmpfs_validate_free(&ctx);
                return 0;
            }
            if (node->type == VFS_NODE_FILE && node->private != 0) {
                if (tmpfs_seen_record(ctx.inodes, ctx.inode_cap,
                                      &ctx.inodes_seen,
                                      node->private) != 0 ||
                    tmpfs_inode_valid_ctx(
                        &ctx, (struct tmpfs_inode *)node->private,
                        node->size) == 0) {
                    tmpfs_validate_free(&ctx);
                    return 0;
                }
            }
            ctx.inodes_count++;
            ctx.bytes_seen += node->fs_accounted_size;
            if (ctx.physical_blocks_seen > state->physical_blocks ||
                ctx.physical_bytes_seen > state->physical_bytes) {
                tmpfs_validate_free(&ctx);
                return 0;
            }
        }
    }
    tmpfs_validate_free(&ctx);
    return 1;
}

static int tmpfs_state_valid(struct tmpfs_state *state, struct vfs_node *node)
{
    return tmpfs_state_valid_mode(state, node, 0);
}

static struct tmpfs_radix *tmpfs_radix_alloc(struct tmpfs_state *state,
                                             uint64_t owner_id,
                                             uint64_t base_index,
                                             uint32_t level)
{
    struct tmpfs_radix *node;

    if (tmpfs_physical_can_add(state, sizeof(struct tmpfs_radix), 0) == 0) {
        return 0;
    }
    node = (struct tmpfs_radix *)kzalloc(sizeof(*node));
    if (node != 0) {
        node->owner_id = owner_id;
        node->base_index = base_index;
        node->level = level;
        tmpfs_physical_add(state, sizeof(*node), 0);
    }
    return node;
}

static void tmpfs_radix_free_node(struct tmpfs_state *state,
                                  struct tmpfs_radix *node)
{
    if (node == 0) {
        return;
    }
    tmpfs_physical_sub(state, sizeof(*node), 0);
    kfree(node);
}

static struct tmpfs_block *tmpfs_block_alloc(struct tmpfs_state *state,
                                            uint64_t index,
                                            uint64_t owner_id)
{
    struct tmpfs_block *block;
    uint8_t *data;

    if (tmpfs_physical_can_add(state, sizeof(struct tmpfs_block) +
                                          TMPFS_BLOCK_SIZE,
                               1) == 0) {
        return 0;
    }
    block = (struct tmpfs_block *)kzalloc(sizeof(*block));
    if (block == 0) {
        return 0;
    }
    data = (uint8_t *)kzalloc(TMPFS_BLOCK_SIZE);
    if (data == 0) {
        kfree(block);
        return 0;
    }
    block->index = index;
    block->data = data;
    block->next = 0;
    block->owner_id = owner_id;
    tmpfs_physical_add(state, sizeof(*block) + TMPFS_BLOCK_SIZE, 1);
    return block;
}

static void tmpfs_block_free(struct tmpfs_state *state,
                             struct tmpfs_block *block)
{
    if (block == 0) {
        return;
    }
    if (block->data != 0) {
        kfree(block->data);
        block->data = 0;
    }
    tmpfs_physical_sub(state, sizeof(*block) + TMPFS_BLOCK_SIZE, 1);
    kfree(block);
}

static void tmpfs_block_list_free(struct tmpfs_state *state,
                                  struct tmpfs_block *blocks)
{
    while (blocks != 0) {
        struct tmpfs_block *next = blocks->next;

        tmpfs_block_free(state, blocks);
        blocks = next;
    }
}

static void tmpfs_radix_free_tree(struct tmpfs_state *state,
                                  struct tmpfs_radix *node, int shift)
{
    uint32_t slot;

    if (node == 0) {
        return;
    }
    for (slot = 0; slot < TMPFS_RADIX_SLOTS; ++slot) {
        void *entry = node->slots[slot];

        if (entry == 0) {
            continue;
        }
        if (shift == 0) {
            tmpfs_block_free(state, (struct tmpfs_block *)entry);
        } else {
            tmpfs_radix_free_tree(state, (struct tmpfs_radix *)entry,
                                  shift - (int)TMPFS_RADIX_SHIFT);
        }
    }
    tmpfs_radix_free_node(state, node);
}

static struct tmpfs_inode *tmpfs_inode_alloc(struct tmpfs_state *state)
{
    struct tmpfs_inode *inode;

    if (tmpfs_physical_can_add(state, sizeof(struct tmpfs_inode), 0) == 0) {
        return 0;
    }
    inode = (struct tmpfs_inode *)kzalloc(sizeof(*inode));
    if (inode != 0) {
        inode->owner_id = state->owner_id;
        inode->inode_id = tmpfs_next_owner_id();
        tmpfs_physical_add(state, sizeof(*inode), 0);
    }
    return inode;
}

static void tmpfs_inode_free(struct tmpfs_state *state,
                             struct tmpfs_inode *inode)
{
    if (inode == 0) {
        return;
    }
    if (inode->root != 0) {
        tmpfs_radix_free_tree(state, inode->root, TMPFS_RADIX_ROOT_SHIFT);
        inode->root = 0;
    }
    tmpfs_physical_sub(state, sizeof(*inode), 0);
    kfree(inode);
}

static struct tmpfs_block *tmpfs_radix_get(struct tmpfs_inode *inode,
                                           uint64_t index)
{
    struct tmpfs_radix *node;
    uint32_t shift;

    if (inode == 0 || inode->root == 0) {
        return 0;
    }
    if (index > (TMPFS_MAX_FILE_BYTES - 1u) / TMPFS_BLOCK_SIZE) {
        return 0;
    }
    node = (struct tmpfs_radix *)inode->root->slots[
        (index >> TMPFS_RADIX_ROOT_SHIFT) & TMPFS_RADIX_MASK];
    if (node == 0) {
        return 0;
    }
    shift = TMPFS_RADIX_ROOT_SHIFT - TMPFS_RADIX_SHIFT;
    node = (struct tmpfs_radix *)node->slots[(index >> shift) &
                                             TMPFS_RADIX_MASK];
    if (node == 0) {
        return 0;
    }
    return (struct tmpfs_block *)node->slots[index & TMPFS_RADIX_MASK];
}

static int tmpfs_radix_node_empty(struct tmpfs_radix *node)
{
    uint32_t slot;

    for (slot = 0; slot < TMPFS_RADIX_SLOTS; ++slot) {
        if (node->slots[slot] != 0) {
            return 0;
        }
    }
    return 1;
}

static int tmpfs_radix_insert_rec(struct tmpfs_state *state,
                                  struct tmpfs_radix **nodep,
                                  uint64_t index, int shift,
                                  struct tmpfs_block *block,
                                  uint64_t owner_id,
                                  uint64_t base_index)
{
    struct tmpfs_radix *node = *nodep;
    int created = 0;
    uint32_t slot = (uint32_t)((index >> shift) & TMPFS_RADIX_MASK);

    if (node == 0) {
        node = tmpfs_radix_alloc(state, owner_id, base_index,
                                 (uint32_t)shift);
        if (node == 0) {
            return -1;
        }
        *nodep = node;
        created = 1;
    }
    if (shift == 0) {
        if (node->slots[slot] != 0) {
            if (created != 0) {
                tmpfs_radix_free_node(state, node);
                *nodep = 0;
            }
            return -1;
        }
        node->slots[slot] = block;
        return 0;
    }
    {
        struct tmpfs_radix *child =
            (struct tmpfs_radix *)node->slots[slot];
        struct tmpfs_radix **childp = &child;
        uint64_t child_base =
            base_index +
            ((uint64_t)slot << (unsigned)shift);

        if (tmpfs_radix_insert_rec(state, childp, index,
                                   shift - (int)TMPFS_RADIX_SHIFT,
                                   block, owner_id, child_base) != 0) {
            if (created != 0) {
                tmpfs_radix_free_node(state, node);
                *nodep = 0;
            }
            return -1;
        }
        node->slots[slot] = child;
    }
    return 0;
}

static int tmpfs_radix_insert(struct tmpfs_state *state,
                              struct tmpfs_inode *inode, uint64_t index,
                              struct tmpfs_block *block)
{
    if (state == 0 || inode == 0 || block == 0) {
        return -1;
    }
    if (index > (TMPFS_MAX_FILE_BYTES - 1u) / TMPFS_BLOCK_SIZE) {
        return -1;
    }
    return tmpfs_radix_insert_rec(state, &inode->root, index,
                                  TMPFS_RADIX_ROOT_SHIFT, block,
                                  inode->inode_id, 0);
}

static struct tmpfs_block *tmpfs_radix_remove_rec(struct tmpfs_state *state,
                                                  struct tmpfs_radix **nodep,
                                                  uint64_t index, int shift)
{
    struct tmpfs_radix *node = *nodep;
    struct tmpfs_block *block;
    uint32_t slot;

    if (node == 0) {
        return 0;
    }
    slot = (uint32_t)((index >> shift) & TMPFS_RADIX_MASK);
    if (shift == 0) {
        block = (struct tmpfs_block *)node->slots[slot];
        if (block == 0) {
            return 0;
        }
        node->slots[slot] = 0;
        if (tmpfs_radix_node_empty(node) != 0) {
            tmpfs_radix_free_node(state, node);
            *nodep = 0;
        }
        return block;
    }
    {
        struct tmpfs_radix *child =
            (struct tmpfs_radix *)node->slots[slot];

        if (child == 0) {
            return 0;
        }
        block = tmpfs_radix_remove_rec(state, &child, index,
                                       shift - (int)TMPFS_RADIX_SHIFT);
        if (block == 0) {
            return 0;
        }
        node->slots[slot] = child;
        if (tmpfs_radix_node_empty(node) != 0) {
            tmpfs_radix_free_node(state, node);
            *nodep = 0;
        }
    }
    return block;
}

static struct tmpfs_block *tmpfs_radix_remove(struct tmpfs_state *state,
                                              struct tmpfs_inode *inode,
                                              uint64_t index)
{
    if (state == 0 || inode == 0 || inode->root == 0) {
        return 0;
    }
    return tmpfs_radix_remove_rec(state, &inode->root, index,
                                  TMPFS_RADIX_ROOT_SHIFT);
}

static void tmpfs_radix_trim_rec(struct tmpfs_state *state,
                                 struct tmpfs_radix **nodep, int shift,
                                 uint64_t base, uint64_t keep)
{
    struct tmpfs_radix *node = *nodep;
    int changed = 0;
    uint32_t slot;

    if (node == 0) {
        return;
    }
    for (slot = 0; slot < TMPFS_RADIX_SLOTS; ++slot) {
        void *entry = node->slots[slot];

        if (entry == 0) {
            continue;
        }
        if (shift == 0) {
            if (base + (uint64_t)slot >= keep) {
                node->slots[slot] = 0;
                tmpfs_block_free(state, (struct tmpfs_block *)entry);
                changed = 1;
            }
        } else {
            uint64_t child_base =
                base + ((uint64_t)slot << (unsigned)shift);
            uint64_t span = 1ULL << (unsigned)shift;

            if (child_base >= keep) {
                node->slots[slot] = 0;
                tmpfs_radix_free_tree(
                    state, (struct tmpfs_radix *)entry,
                    shift - (int)TMPFS_RADIX_SHIFT);
                changed = 1;
            } else if (child_base + span <= keep) {
                continue;
            } else {
                struct tmpfs_radix *child =
                    (struct tmpfs_radix *)entry;

                tmpfs_radix_trim_rec(
                    state, &child, shift - (int)TMPFS_RADIX_SHIFT,
                    child_base, keep);
                node->slots[slot] = child;
                changed = 1;
            }
        }
    }
    if (changed != 0 && tmpfs_radix_node_empty(node) != 0) {
        tmpfs_radix_free_node(state, node);
        *nodep = 0;
    }
}

static void tmpfs_radix_trim(struct tmpfs_state *state,
                             struct tmpfs_inode *inode, uint64_t keep)
{
    if (inode == 0) {
        return;
    }
    if (keep == 0) {
        if (inode->root != 0) {
            tmpfs_radix_free_tree(state, inode->root,
                                  TMPFS_RADIX_ROOT_SHIFT);
            inode->root = 0;
        }
        return;
    }
    if (inode->root != 0) {
        tmpfs_radix_trim_rec(state, &inode->root, TMPFS_RADIX_ROOT_SHIFT,
                             0, keep);
    }
}

static int tmpfs_read(struct vfs_node *node, uint64_t offset, void *buffer,
                      uint32_t length, uint32_t *out_length)
{
    struct tmpfs_state *state;
    struct tmpfs_inode *inode;
    uint64_t end;
    uint64_t first_block;
    uint64_t last_block;
    uint64_t block_index;
    VFS_LOCK_GUARD();

    if (node == 0 || out_length == 0) {
        return -1;
    }
    *out_length = 0;
    if (node->type != VFS_NODE_FILE) {
        return -1;
    }
    state = tmpfs_state_of(node);
    if (tmpfs_state_valid(state, node) == 0) {
        return -1;
    }
    if (length == 0) {
        return 0;
    }
    if (buffer == 0) {
        return -1;
    }
    if (offset >= node->size) {
        return 0;
    }

    if ((uint64_t)length > node->size - offset) {
        length = (uint32_t)(node->size - offset);
    }
    if (length > TMPFS_MAX_IO_BYTES) {
        return -1;
    }
    end = offset + (uint64_t)length;
    inode = tmpfs_inode_of(node);
    first_block = offset / TMPFS_BLOCK_SIZE;
    last_block = (end - 1u) / TMPFS_BLOCK_SIZE;
    if (inode != 0 && inode->root != 0) {
        for (block_index = first_block; block_index <= last_block;
             ++block_index) {
            struct tmpfs_block *block =
                tmpfs_radix_get(inode, block_index);

            if (block != 0 &&
                (block->index != block_index || block->data == 0)) {
                return -1;
            }
        }
    }
    memset(buffer, 0, length);
    if (inode == 0 || inode->root == 0) {
        *out_length = length;
        return 0;
    }
    for (block_index = first_block; block_index <= last_block;
         ++block_index) {
        struct tmpfs_block *block =
            tmpfs_radix_get(inode, block_index);
        uint64_t block_start;
        uint64_t read_start;
        uint64_t read_end;

        if (block == 0) {
            continue;
        }
        block_start = block_index * TMPFS_BLOCK_SIZE;
        read_start = block_start > offset ? block_start : offset;
        read_end = block_start + TMPFS_BLOCK_SIZE < end
                       ? block_start + TMPFS_BLOCK_SIZE
                       : end;
        memcpy((uint8_t *)buffer + (read_start - offset),
               block->data + (read_start - block_start),
               (size_t)(read_end - read_start));
    }

    *out_length = length;
    return 0;
}

static void tmpfs_rollback_blocks(struct tmpfs_state *state,
                                  struct tmpfs_inode *inode,
                                  struct tmpfs_block *blocks)
{
    while (blocks != 0) {
        struct tmpfs_block *next = blocks->next;
        struct tmpfs_block *removed =
            tmpfs_radix_remove(state, inode, blocks->index);

        if (removed == blocks) {
            tmpfs_block_free(state, blocks);
        } else {
            if (removed != 0) {
                tmpfs_block_free(state, removed);
            }
            tmpfs_block_free(state, blocks);
        }
        blocks = next;
    }
}

static int tmpfs_write(struct vfs_node *node, uint64_t offset,
                       const void *buffer, uint32_t length,
                       uint32_t *out_length)
{
    struct tmpfs_state *state;
    struct tmpfs_inode *inode;
    struct tmpfs_block *prepared = 0;
    struct tmpfs_block *inserted = 0;
    uint64_t old_size;
    uint64_t new_size;
    uint64_t end;
    uint64_t delta;
    uint64_t first_block;
    uint64_t last_block;
    uint64_t block_index;
    int new_inode = 0;
    VFS_LOCK_GUARD();

    if (node == 0 || out_length == 0) {
        return -1;
    }
    *out_length = 0;
    if (node->type != VFS_NODE_FILE) {
        return -1;
    }
    state = tmpfs_state_of(node);
    if (tmpfs_state_valid(state, node) == 0) {
        return -1;
    }
    if (offset > TMPFS_MAX_FILE_BYTES ||
        (uint64_t)length > TMPFS_MAX_FILE_BYTES - offset) {
        return -1;
    }
    if (length == 0) {
        return 0;
    }
    if (buffer == 0 || length > TMPFS_MAX_IO_BYTES) {
        return -1;
    }

    old_size = node->size;
    end = offset + (uint64_t)length;
    new_size = end > old_size ? end : old_size;
    delta = new_size - old_size;
    if (delta > state->max_bytes - state->bytes_used) {
        return -1;
    }

    inode = tmpfs_inode_of(node);
    if (inode == 0) {
        inode = tmpfs_inode_alloc(state);
        if (inode == 0) {
            return -1;
        }
        new_inode = 1;
    }

    first_block = offset / TMPFS_BLOCK_SIZE;
    last_block = (end - 1u) / TMPFS_BLOCK_SIZE;
    for (block_index = first_block; block_index <= last_block;
         ++block_index) {
        struct tmpfs_block *existing =
            tmpfs_radix_get(inode, block_index);
        struct tmpfs_block *block;

        if (existing != 0) {
            if (existing->index != block_index ||
                existing->data == 0) {
                tmpfs_block_list_free(state, prepared);
                if (new_inode != 0) {
                    tmpfs_inode_free(state, inode);
                }
                return -1;
            }
            continue;
        }
        block = tmpfs_block_alloc(state, block_index, inode->inode_id);
        if (block == 0) {
            tmpfs_block_list_free(state, prepared);
            if (new_inode != 0) {
                tmpfs_inode_free(state, inode);
            }
            return -1;
        }
        block->next = prepared;
        prepared = block;
    }

    while (prepared != 0) {
        struct tmpfs_block *block = prepared;
        struct tmpfs_block *remaining = prepared->next;

        block->next = 0;
        if (tmpfs_radix_insert(state, inode, block->index, block) != 0) {
            tmpfs_block_free(state, block);
            tmpfs_block_list_free(state, remaining);
            tmpfs_rollback_blocks(state, inode, inserted);
            if (new_inode != 0) {
                tmpfs_inode_free(state, inode);
            }
            return -1;
        }
        block->next = inserted;
        inserted = block;
        prepared = remaining;
    }

    for (block_index = first_block; block_index <= last_block;
         ++block_index) {
        struct tmpfs_block *block =
            tmpfs_radix_get(inode, block_index);

        if (block == 0 || block->index != block_index ||
            block->data == 0) {
            tmpfs_rollback_blocks(state, inode, inserted);
            if (new_inode != 0) {
                tmpfs_inode_free(state, inode);
            }
            return -1;
        }
    }

    for (block_index = first_block; block_index <= last_block;
         ++block_index) {
        struct tmpfs_block *block =
            tmpfs_radix_get(inode, block_index);
        uint64_t block_start = block_index * TMPFS_BLOCK_SIZE;
        uint64_t write_start =
            block_start > offset ? block_start : offset;
        uint64_t write_end =
            block_start + TMPFS_BLOCK_SIZE < end
                ? block_start + TMPFS_BLOCK_SIZE
                : end;
        uint64_t source = write_start - offset;
        uint64_t target = write_start - block_start;

        memcpy(block->data + target,
               (const uint8_t *)buffer + source,
               (size_t)(write_end - write_start));
    }

    /*
     * The temporary rollback list reused block->next while preparing and
     * inserting blocks.  Persisted radix-tree blocks must always have a
     * cleared link so structural validation can reject malformed chains.
     */
    while (inserted != 0) {
        struct tmpfs_block *next = inserted->next;

        inserted->next = 0;
        inserted = next;
    }

    if (new_inode != 0) {
        node->private = inode;
    }
    node->size = new_size;
    node->fs_accounted_size = new_size;
    state->bytes_used += delta;
    if (state->bytes_used > state->bytes_peak) {
        state->bytes_peak = state->bytes_used;
    }
    *out_length = length;
    return 0;
}

static int tmpfs_truncate(struct vfs_node *node, uint64_t size)
{
    struct tmpfs_state *state;
    struct tmpfs_inode *inode;
    uint64_t old_size;
    VFS_LOCK_GUARD();

    if (node == 0 || node->type != VFS_NODE_FILE ||
        size > TMPFS_MAX_FILE_BYTES) {
        return -1;
    }

    state = tmpfs_state_of(node);
    if (tmpfs_state_valid(state, node) == 0) {
        return -1;
    }

    old_size = node->size;
    if (size > old_size) {
        uint64_t delta = size - old_size;

        if (delta > state->max_bytes - state->bytes_used) {
            return -1;
        }
    } else if (size < old_size) {
        uint64_t released = old_size - size;

        if (released > state->bytes_used) {
            return -1;
        }
    }

    inode = tmpfs_inode_of(node);
    if (size < old_size && inode != 0) {
        if (size == 0) {
            node->private = 0;
            tmpfs_inode_free(state, inode);
            inode = 0;
        } else {
            uint64_t keep_blocks =
                (size + TMPFS_BLOCK_SIZE - 1u) / TMPFS_BLOCK_SIZE;

            tmpfs_radix_trim(state, inode, keep_blocks);
            if (inode->root == 0) {
                node->private = 0;
                tmpfs_inode_free(state, inode);
                inode = 0;
            }
        }
    }

    if (size > 0 && (size % TMPFS_BLOCK_SIZE) != 0 && inode != 0) {
        struct tmpfs_block *tail =
            tmpfs_radix_get(inode, size / TMPFS_BLOCK_SIZE);

        if (tail != 0 && tail->data != 0) {
            uint32_t offset = (uint32_t)(size % TMPFS_BLOCK_SIZE);

            memset(tail->data + offset, 0, TMPFS_BLOCK_SIZE - offset);
        }
    }

    if (size >= old_size) {
        state->bytes_used += size - old_size;
    } else {
        state->bytes_used -= old_size - size;
    }
    node->size = size;
    node->fs_accounted_size = size;
    if (state->bytes_used > state->bytes_peak) {
        state->bytes_peak = state->bytes_used;
    }
    return 0;
}

static int tmpfs_remove(struct vfs_node *node)
{
    struct tmpfs_state *state;
    VFS_LOCK_GUARD();

    if (node == 0) {
        return -1;
    }
    state = tmpfs_state_of(node);
    if (tmpfs_state_valid(state, node) == 0) {
        return -1;
    }
    if (node->type == VFS_NODE_DIR) {
        if (node->first_child != 0 || node->parent == 0) {
            return -1;
        }
        return 0;
    }
    if (node->type != VFS_NODE_FILE && node->type != VFS_NODE_DEV) {
        return -1;
    }
    if (node->type == VFS_NODE_FILE && node->private != 0 &&
        tmpfs_inode_of(node) == 0) {
        return -1;
    }
    return 0;
}

static int tmpfs_reserve_node(struct vfs_node *fs_root)
{
    struct tmpfs_state *state;
    VFS_LOCK_GUARD();

    state = tmpfs_state_of(fs_root);
    if (tmpfs_state_valid(state, fs_root) == 0 ||
        state->inodes_used >= state->max_inodes) {
        return -1;
    }
    state->inodes_used++;
    return 0;
}

static void tmpfs_retain(struct vfs_node *node)
{
    struct tmpfs_state *state;
    VFS_LOCK_GUARD();

    if (node == 0) {
        return;
    }
    state = tmpfs_state_of(node);
    if (tmpfs_state_valid_mode(state, node, 1) == 0) {
        return;
    }
    if (state->refs < ~(uint64_t)0) {
        state->refs++;
    }
}

static void tmpfs_release(struct vfs_node *node)
{
    struct tmpfs_state *state;
    VFS_LOCK_GUARD();

    if (node == 0) {
        return;
    }
    state = tmpfs_state_of(node);
    if (state == 0) {
        return;
    }
    if (heap_pointer_valid(state, sizeof(*state)) == 0 ||
        tmpfs_state_sane(state) == 0) {
        /*
         * A heap-valid but malformed state pointer is untrusted: never read
         * or mutate fields such as refs/inodes_used/bytes_used and never
         * kfree() it here.  Clear only the node's own linkage.
         */
        node->private = 0;
        node->fs_accounted_size = 0;
        node->fs_quota_counted = 0;
        node->fs_data = 0;
        return;
    }
    if (tmpfs_state_valid(state, node) == 0) {
        node->private = 0;
        node->fs_accounted_size = 0;
        node->fs_quota_counted = 0;
        node->fs_data = 0;
        return;
    }
    if (node->type == VFS_NODE_FILE && node->private != 0) {
        struct tmpfs_inode *inode = (struct tmpfs_inode *)node->private;

        node->private = 0;
        tmpfs_inode_free(state, inode);
    }
    if (state->bytes_used >= node->fs_accounted_size) {
        state->bytes_used -= node->fs_accounted_size;
    } else {
        state->bytes_used = 0;
    }
    if (state->inodes_used > 0) {
        state->inodes_used--;
    }
    node->fs_accounted_size = 0;
    node->fs_quota_counted = 0;
    node->private = 0;
    node->fs_data = 0;
    if (state->root == node) {
        state->root = 0;
    }
    if (state->refs > 0) {
        state->refs--;
    }
    if (state->refs == 0) {
        state->root = 0;
        kfree(state);
    }
}

static const struct vfs_ops tmpfs_file_ops = {
    tmpfs_read,
    tmpfs_write,
    tmpfs_truncate,
    tmpfs_remove,
    0,
    0,
    tmpfs_retain,
    tmpfs_release,
    tmpfs_reserve_node
};

const struct vfs_ops *tmpfs_ops(void)
{
    return &tmpfs_file_ops;
}

struct vfs_node *tmpfs_create_root_with_limits(uint64_t max_bytes,
                                                uint64_t max_inodes)
{
    struct tmpfs_state *state;
    struct vfs_node *root;
    VFS_LOCK_GUARD();

    /*
     * Reject out-of-range limits explicitly.  Silently substituting the much
     * smaller defaults hides misconfiguration and creates unexpected quota
     * failures (or downgraded isolation) for the caller.
     */
    if (max_bytes == 0 || max_bytes > TMPFS_MAX_BYTES_LIMIT ||
        max_inodes == 0 || max_inodes > TMPFS_MAX_INODES_LIMIT) {
        return 0;
    }

    state = (struct tmpfs_state *)kzalloc(sizeof(*state));
    if (state == 0) {
        return 0;
    }
    state->max_bytes = max_bytes;
    state->max_inodes = max_inodes;
    state->inodes_used = 1;
    state->refs = 1;
    state->owner_id = tmpfs_next_owner_id();

    root = vfs_node_create_root("/", VFS_NODE_DIR, 0755u);
    if (root == 0) {
        kfree(state);
        return 0;
    }
    root->ops = &tmpfs_file_ops;
    root->private = 0;
    root->fs_data = state;
    root->fs_quota_counted = 1;
    state->root = root;
    return root;
}

struct vfs_node *tmpfs_create_root(uint64_t max_bytes)
{
    return tmpfs_create_root_with_limits(max_bytes,
                                         TMPFS_DEFAULT_MAX_INODES);
}

uint64_t tmpfs_bytes_used(struct vfs_node *root)
{
    struct tmpfs_state *state;
    uint64_t used;
    VFS_LOCK_GUARD();

    state = tmpfs_state_of(root);
    if (tmpfs_state_valid(state, root) == 0) {
        return 0;
    }
    used = state->bytes_used;
    return used;
}

uint64_t tmpfs_inodes_used(struct vfs_node *root)
{
    struct tmpfs_state *state;
    uint64_t used;
    VFS_LOCK_GUARD();

    state = tmpfs_state_of(root);
    if (tmpfs_state_valid(state, root) == 0) {
        return 0;
    }
    used = state->inodes_used;
    return used;
}

uint64_t tmpfs_max_bytes(struct vfs_node *root)
{
    struct tmpfs_state *state;
    VFS_LOCK_GUARD();

    state = tmpfs_state_of(root);
    if (tmpfs_state_valid(state, root) == 0) {
        return 0;
    }
    return state->max_bytes;
}

uint64_t tmpfs_max_inodes(struct vfs_node *root)
{
    struct tmpfs_state *state;
    VFS_LOCK_GUARD();

    state = tmpfs_state_of(root);
    if (tmpfs_state_valid(state, root) == 0) {
        return 0;
    }
    return state->max_inodes;
}
