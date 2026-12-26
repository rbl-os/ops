#include "futex_selftest.h"

#include "futex.h"
#include "memutil.h"
#include "mmap.h"
#include "sched.h"
#include "serial.h"
#include "uaccess.h"

#define FUTEX_TEST_WAIT_WORD 0u
#define FUTEX_TEST_ORDER_WORD 4u
#define FUTEX_TEST_SPACE_WORD 8u
#define FUTEX_TEST_ROBUST_WORD 16u
#define FUTEX_TEST_ROBUST_SPARE 18u
#define FUTEX_TEST_LEN0_WORD 20u
#define FUTEX_TEST_RANGE_WORD 24u
#define FUTEX_TEST_FOREIGN_WORD 28u
#define FUTEX_TEST_FREE_WORD 32u
#define FUTEX_TEST_PI_WORD 40u
#define FUTEX_TEST_COLLISION_START 64u

static struct mmap_space *futex_test_space;
static volatile uint32_t *futex_test_words;

static int futex_test_fail(const char *stage)
{
    serial_puts("RBOS_L3_FUTEX_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int futex_test_set(volatile uint32_t *word, uint32_t value)
{
    return copy_to_user((void *)(uintptr_t)word, &value, sizeof(value));
}

static int futex_test_get(volatile uint32_t *word, uint32_t *value)
{
    return copy_from_user(value, (const void *)(uintptr_t)word,
                          sizeof(*value));
}

static int futex_test_expect(volatile uint32_t *word, uint32_t expected,
                             const char *stage)
{
    uint32_t value = 0;

    if (futex_test_get(word, &value) != 0 || value != expected) {
        return futex_test_fail(stage);
    }

    return 0;
}

static int futex_test_begin(void)
{
    void *area;

    futex_test_space = mmap_space_create();
    if (futex_test_space == 0) {
        return futex_test_fail("space");
    }
    if (mmap_set_current_space(futex_test_space) != 0) {
        return futex_test_fail("space_bind");
    }

    area = mmap_anon(futex_test_space, MMAP_PAGE_SIZE,
                     MMAP_PROT_READ | MMAP_PROT_WRITE |
                         MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (area == 0) {
        return futex_test_fail("space_map");
    }

    futex_test_words = (volatile uint32_t *)area;
    return 0;
}

static int futex_test_end(void)
{
    if (futex_test_space != 0 &&
        mmap_space_destroy(futex_test_space) != 0) {
        return futex_test_fail("space_destroy");
    }

    futex_test_space = 0;
    futex_test_words = 0;
    return 0;
}

static int futex_test_hash(void)
{
    volatile uint32_t words[16];
    uint32_t used[FUTEX_HASH_BUCKETS] = {0};
    uint32_t distinct = 0;
    uint32_t first;

    for (uint32_t index = 0; index < 16; ++index) {
        words[index] = index;
    }

    first = futex_hash_index((uintptr_t)&words[0]);
    if (first >= FUTEX_HASH_BUCKETS) {
        return futex_test_fail("hash_range");
    }
    if (futex_hash_index((uintptr_t)&words[0]) != first) {
        return futex_test_fail("hash_stable");
    }

    for (uint32_t index = 0; index < 16; ++index) {
        uint32_t bucket = futex_hash_index((uintptr_t)&words[index]);

        if (bucket >= FUTEX_HASH_BUCKETS) {
            return futex_test_fail("hash_index");
        }
        if (used[bucket] == 0) {
            used[bucket] = 1;
            distinct++;
        }
    }
    if (distinct < 8) {
        return futex_test_fail("hash_spread");
    }

    serial_puts("RBOS_L3_FUTEX_HASH_OK BUCKETS=");
    serial_write_hex(FUTEX_HASH_BUCKETS);
    serial_puts(" DISTINCT=");
    serial_write_hex(distinct);
    serial_puts(" PROBE=");
    serial_write_hex(first);
    serial_puts("\n");

    return 0;
}

static int futex_test_find_collision(uint32_t *first, uint32_t *second)
{
    int seen[FUTEX_HASH_BUCKETS];

    for (uint32_t index = 0; index < FUTEX_HASH_BUCKETS; ++index) {
        seen[index] = -1;
    }

    for (uint32_t index = FUTEX_TEST_COLLISION_START;
         index < MMAP_PAGE_SIZE / sizeof(uint32_t); ++index) {
        uint32_t bucket =
            futex_hash_index((uintptr_t)&futex_test_words[index]);

        if (seen[bucket] < 0) {
            seen[bucket] = (int)index;
        } else if ((uint32_t)seen[bucket] != index) {
            *first = (uint32_t)seen[bucket];
            *second = index;
            return 0;
        }
    }

    return -1;
}

static int futex_test_invalid(void)
{
    volatile uint32_t *unaligned =
        (volatile uint32_t *)((uintptr_t)&futex_test_words[0] + 2u);
    volatile uint32_t *word = &futex_test_words[FUTEX_TEST_WAIT_WORD];

    if (futex_wait_enqueue(0, 0, 1, 1, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("nil_wait_enqueue");
    }
    if (futex_wait(0, 0, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("nil_wait");
    }
    if (futex_wake(0, 1, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("nil_wake");
    }
    if (futex_wait_enqueue(unaligned, 0, 1, 1, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("unaligned_wait_enqueue");
    }
    if (futex_wait(unaligned, 0, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("unaligned_wait");
    }
    if (futex_wake(unaligned, 1, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("unaligned_wake");
    }
    if (futex_wait_enqueue(word, 0, 1, 1, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("zero_bitset_enqueue");
    }
    if (futex_wait(word, 0, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("zero_bitset_wait");
    }
    if (futex_wake(word, 1, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("zero_bitset_wake");
    }
    if (futex_wait_enqueue(word, 0, 0, 1, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("zero_tid_enqueue");
    }
    if (futex_wait_enqueue(word, 0, 1, 0, 1) != -FUTEX_EINVAL) {
        return futex_test_fail("zero_pid_enqueue");
    }
    if (futex_wait_enqueue(word, 0, FUTEX_TID_MASK + 1u, 1, 1) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("large_tid_enqueue");
    }
    if (futex_wait_enqueue(word, 0, 1, FUTEX_TID_MASK + 1u, 1) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("large_pid_enqueue");
    }

    return 0;
}

static int futex_test_wait_wake(void)
{
    volatile uint32_t *word = &futex_test_words[FUTEX_TEST_WAIT_WORD];
    volatile uint32_t *first;
    volatile uint32_t *second;
    uint32_t first_index = 0;
    uint32_t second_index = 0;

    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("wait_word_init");
    }

    if (futex_wait_enqueue(word, 1, 201, 401, 0x1u) != -FUTEX_EAGAIN) {
        return futex_test_fail("wait_eagain");
    }
    if (futex_address_depth(word) != 0) {
        return futex_test_fail("eagain_queued");
    }

    if (futex_wait_enqueue(word, 0, 201, 401, 0x1u) != 0) {
        return futex_test_fail("enqueue_201");
    }
    if (futex_wait_enqueue(word, 0, 202, 401, 0x2u) != 0) {
        return futex_test_fail("enqueue_202");
    }
    if (futex_wait_enqueue(word, 0, 203, 401, 0x1u) != 0) {
        return futex_test_fail("enqueue_203");
    }
    if (futex_address_depth(word) != 3) {
        return futex_test_fail("depth_three");
    }
    if (futex_bucket_depth(word) != 3) {
        return futex_test_fail("bucket_depth_address");
    }

    if (futex_wake(word, 1, 0x2u) != 1) {
        return futex_test_fail("wake_bitset");
    }
    if (futex_address_depth(word) != 2) {
        return futex_test_fail("wake_bitset_depth");
    }
    if (futex_wake(word, 1, 0x1u) != 1) {
        return futex_test_fail("wake_first");
    }
    if (futex_address_depth(word) != 1) {
        return futex_test_fail("wake_first_depth");
    }
    if (futex_wake(word, 8, 0x1u) != 1) {
        return futex_test_fail("wake_overcount");
    }
    if (futex_address_depth(word) != 0) {
        return futex_test_fail("wake_overcount_depth");
    }
    if (futex_wake(word, 1, FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("wake_empty");
    }
    if (futex_wake(word, 0, FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("wake_zero");
    }

    if (futex_test_find_collision(&first_index, &second_index) != 0) {
        return futex_test_fail("collision_find");
    }

    first = &futex_test_words[first_index];
    second = &futex_test_words[second_index];
    if (futex_hash_index((uintptr_t)first) !=
        futex_hash_index((uintptr_t)second)) {
        return futex_test_fail("collision_hash");
    }
    if (futex_test_set(first, 0) != 0 || futex_test_set(second, 0) != 0) {
        return futex_test_fail("collision_init");
    }

    if (futex_wait_enqueue(first, 0, 211, 402, 0x1u) != 0) {
        return futex_test_fail("collision_enqueue_first");
    }
    if (futex_wait_enqueue(second, 0, 212, 402, 0x2u) != 0) {
        return futex_test_fail("collision_enqueue_second");
    }
    if (futex_address_depth(first) != 1 ||
        futex_address_depth(second) != 1) {
        return futex_test_fail("collision_depth");
    }
    if (futex_bucket_depth(first) != 1 ||
        futex_bucket_depth(second) != 1) {
        return futex_test_fail("collision_bucket_depth");
    }
    if (futex_wake(first, 1, 0x2u) != 0) {
        return futex_test_fail("collision_cross_wake");
    }
    if (futex_address_depth(first) != 1 ||
        futex_address_depth(second) != 1) {
        return futex_test_fail("collision_cross_depth");
    }
    if (futex_wake(second, 1, 0x2u) != 1) {
        return futex_test_fail("collision_second_wake");
    }
    if (futex_address_depth(first) != 1 ||
        futex_address_depth(second) != 0) {
        return futex_test_fail("collision_second_depth");
    }
    if (futex_wake(first, 1, 0x1u) != 1) {
        return futex_test_fail("collision_first_wake");
    }
    if (futex_address_depth(first) != 0) {
        return futex_test_fail("collision_first_depth");
    }

    serial_puts("RBOS_L3_FUTEX_WAIT_WAKE_OK DEPTH=");
    serial_write_hex(futex_address_depth(word));
    serial_puts(" COLLISION=");
    serial_write_hex(first_index);
    serial_puts(",");
    serial_write_hex(second_index);
    serial_puts("\n");

    return 0;
}

static int futex_test_pool_exhaustion(void)
{
    volatile uint32_t *word = &futex_test_words[FUTEX_TEST_WAIT_WORD];

    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("pool_word_init");
    }
    for (uint32_t index = 0; index < FUTEX_MAX_WAITERS; ++index) {
        if (futex_wait_enqueue(word, 0, 900u + index, 800,
                               FUTEX_BITSET_MATCH_ANY) != 0) {
            return futex_test_fail("pool_enqueue");
        }
    }
    if (futex_address_depth(word) != FUTEX_MAX_WAITERS) {
        return futex_test_fail("pool_depth_full");
    }
    if (futex_wait_enqueue(word, 0, 950, 800, FUTEX_BITSET_MATCH_ANY) !=
        -FUTEX_ENOMEM) {
        return futex_test_fail("pool_exhausted");
    }
    if (futex_wait_enqueue(word, 1, 951, 800, FUTEX_BITSET_MATCH_ANY) !=
        -FUTEX_EAGAIN) {
        return futex_test_fail("pool_mismatch_not_eagain");
    }
    if (futex_address_depth(word) != FUTEX_MAX_WAITERS) {
        return futex_test_fail("pool_depth_after_reject");
    }
    if (futex_wait_cancel(word, 900, 800) != 1) {
        return futex_test_fail("pool_cancel");
    }
    if (futex_address_depth(word) != FUTEX_MAX_WAITERS - 1) {
        return futex_test_fail("pool_depth_after_cancel");
    }
    if (futex_wait_enqueue(word, 0, 900, 800, FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("pool_requeue_after_cancel");
    }
    if (futex_address_depth(word) != FUTEX_MAX_WAITERS) {
        return futex_test_fail("pool_depth_after_requeue");
    }
    if (futex_wake(word, FUTEX_MAX_WAITERS, FUTEX_BITSET_MATCH_ANY) !=
        (int)FUTEX_MAX_WAITERS) {
        return futex_test_fail("pool_drain");
    }
    if (futex_address_depth(word) != 0) {
        return futex_test_fail("pool_depth_after_drain");
    }

    serial_puts("RBOS_L3_FUTEX_POOL_OK WAITERS=");
    serial_write_hex(FUTEX_MAX_WAITERS);
    serial_puts(" EXHAUSTED=1 CANCEL=1\n");
    return 0;
}

static int futex_test_wake_order(void)
{
    volatile uint32_t *word = &futex_test_words[FUTEX_TEST_ORDER_WORD];
    uint32_t tids[4] = {0, 0, 0, 0};

    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("order_word_init");
    }
    for (uint32_t index = 0; index < 3; ++index) {
        uint32_t tid = 221u + index;

        if (futex_wait_enqueue(word, 0, tid, 431, FUTEX_BITSET_MATCH_ANY) !=
            0) {
            return futex_test_fail("order_enqueue");
        }
    }
    if (futex_address_depth(word) != 3) {
        return futex_test_fail("order_depth_before");
    }
    if (futex_wake_collect(word, 3, FUTEX_BITSET_MATCH_ANY, tids, 1) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("order_capacity_reject");
    }
    if (futex_wake_collect(word, 1, FUTEX_BITSET_MATCH_ANY, 0, 1) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("order_capacity_null");
    }
    if (futex_address_depth(word) != 3) {
        return futex_test_fail("order_capacity_side_effect");
    }

    if (futex_wake_collect(word, 2, FUTEX_BITSET_MATCH_ANY, tids, 4) != 2) {
        return futex_test_fail("order_wake_two");
    }
    if (tids[0] != 221u || tids[1] != 222u) {
        return futex_test_fail("order_fifo_first");
    }
    if (futex_address_depth(word) != 1) {
        return futex_test_fail("order_depth_middle");
    }

    tids[0] = 0;
    tids[1] = 0;
    if (futex_wake_collect(word, 4, FUTEX_BITSET_MATCH_ANY, tids, 4) != 1) {
        return futex_test_fail("order_wake_last");
    }
    if (tids[0] != 223u) {
        return futex_test_fail("order_fifo_last");
    }
    if (futex_address_depth(word) != 0) {
        return futex_test_fail("order_depth_after");
    }

    serial_puts("RBOS_L3_FUTEX_ORDER_OK FIFO=221,222,223\n");
    return 0;
}

static int futex_test_address_space(void)
{
    struct mmap_space *space_a = futex_test_space;
    struct mmap_space *space_b;
    volatile uint32_t *word = &futex_test_words[FUTEX_TEST_SPACE_WORD];
    volatile uint32_t *robust_word =
        &futex_test_words[FUTEX_TEST_ROBUST_WORD];
    void *page = (void *)((uintptr_t)futex_test_words &
                          ~(uintptr_t)(MMAP_PAGE_SIZE - 1ULL));
    void *mapped;
    uint32_t id_a;
    uint32_t id_b;

    if (space_a == 0 || space_a->id == 0) {
        return futex_test_fail("space_id");
    }
    id_a = space_a->id;

    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("space_word_init");
    }
    if (futex_wait_enqueue_in_space(word, 0, 231, 431,
                                    FUTEX_BITSET_MATCH_ANY, id_a) != 0) {
        return futex_test_fail("space_enqueue_a");
    }
    if (futex_robust_register(520, (uintptr_t)word, 1) != 0) {
        return futex_test_fail("space_robust_register");
    }
    if (futex_robust_add(520, word) != 0) {
        return futex_test_fail("space_robust_add");
    }
    if (futex_test_set(robust_word, 521u) != 0) {
        return futex_test_fail("space_unmapped_word_init");
    }
    if (futex_wait_enqueue(robust_word, 521u, 233, 431,
                           FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("space_unmapped_enqueue");
    }
    if (futex_robust_register(521, (uintptr_t)robust_word, 1) != 0) {
        return futex_test_fail("space_unmapped_register");
    }
    if (futex_robust_add(521, robust_word) != 0) {
        return futex_test_fail("space_unmapped_add");
    }
    if (futex_robust_register(522, (uintptr_t)word, 1) != 0) {
        return futex_test_fail("space_leak_register");
    }
    if (futex_robust_add(522, word) != 0) {
        return futex_test_fail("space_leak_add");
    }

    if (mmap_unmap(space_a, page, MMAP_PAGE_SIZE) != 0) {
        return futex_test_fail("space_unmap_a");
    }
    if (futex_robust_cleanup(521) != 1) {
        return futex_test_fail("space_unmapped_cleanup");
    }
    if (futex_address_depth_in_space(robust_word, id_a) != 0) {
        return futex_test_fail("space_unmapped_not_woken");
    }
    space_b = mmap_space_create();
    if (space_b == 0) {
        return futex_test_fail("space_create_b");
    }
    mapped = mmap_anon(space_b, MMAP_PAGE_SIZE,
                       MMAP_PROT_READ | MMAP_PROT_WRITE |
                           MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (mapped != page) {
        return futex_test_fail("space_same_va");
    }
    if (mmap_set_current_space(space_b) != 0) {
        return futex_test_fail("space_bind_b");
    }
    id_b = space_b->id;
    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("space_word_init_b");
    }
    if (futex_task_exit(522, 0) != 0) {
        return futex_test_fail("space_task_exit_reclaim");
    }
    if (futex_robust_register(522, (uintptr_t)word, 1) != 0) {
        return futex_test_fail("space_reclaim_register");
    }
    if (futex_robust_add(522, word) != 0) {
        return futex_test_fail("space_reclaim_add");
    }
    if (futex_robust_cleanup(522) != 0) {
        return futex_test_fail("space_reclaim_cleanup");
    }

    if (futex_wake(word, 1, FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("space_cross_wake");
    }
    if (futex_address_depth_in_space(word, id_a) != 1 ||
        futex_address_depth_in_space(word, id_b) != 0) {
        return futex_test_fail("space_cross_depth");
    }

    if (futex_wait_enqueue_in_space(word, 0, 232, 431,
                                    FUTEX_BITSET_MATCH_ANY, id_b) != 0) {
        return futex_test_fail("space_enqueue_b");
    }
    if (futex_address_depth_in_space(word, id_a) != 1 ||
        futex_address_depth_in_space(word, id_b) != 1) {
        return futex_test_fail("space_depth_both");
    }
    if (futex_wake_in_space(word, 1, FUTEX_BITSET_MATCH_ANY, id_b) != 1) {
        return futex_test_fail("space_wake_b");
    }
    if (futex_address_depth_in_space(word, id_a) != 1 ||
        futex_address_depth_in_space(word, id_b) != 0) {
        return futex_test_fail("space_isolation");
    }
    if (futex_wake_in_space(word, 1, FUTEX_BITSET_MATCH_ANY, id_a) != 1) {
        return futex_test_fail("space_wake_a");
    }
    if (futex_address_depth_in_space(word, id_a) != 0) {
        return futex_test_fail("space_depth_after");
    }

    if (futex_robust_add(520, word) != -FUTEX_EINVAL) {
        return futex_test_fail("space_robust_add_cross");
    }
    if (futex_robust_cleanup(520) != -FUTEX_EINVAL) {
        return futex_test_fail("space_robust_cleanup_cross");
    }

    if (mmap_unmap(space_b, page, MMAP_PAGE_SIZE) != 0) {
        return futex_test_fail("space_unmap_b");
    }
    if (mmap_space_destroy(space_b) != 0) {
        return futex_test_fail("space_destroy_b");
    }
    if (mmap_set_current_space(space_a) != 0) {
        return futex_test_fail("space_rebind_a");
    }
    mapped = mmap_anon(space_a, MMAP_PAGE_SIZE,
                       MMAP_PROT_READ | MMAP_PROT_WRITE |
                           MMAP_MAP_ANONYMOUS | MMAP_MAP_PRIVATE);
    if (mapped != page) {
        return futex_test_fail("space_restore_a");
    }
    futex_test_words = (volatile uint32_t *)mapped;
    word = &futex_test_words[FUTEX_TEST_SPACE_WORD];
    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("space_word_restore");
    }
    if (futex_robust_cleanup(520) != 0) {
        return futex_test_fail("space_robust_cleanup_a");
    }

    serial_puts("RBOS_L3_FUTEX_SPACE_OK ISOLATED=1 REAL_SPACES=2 SAME_VA=1 "
                "UNMAPPED_WAKE=1 RECLAIM=1\n");
    return 0;
}

static int futex_test_robust(void)
{
    volatile uint32_t *word =
        &futex_test_words[FUTEX_TEST_ROBUST_WORD];
    volatile uint32_t *spare =
        &futex_test_words[FUTEX_TEST_ROBUST_SPARE];
    volatile uint32_t *len0 = &futex_test_words[FUTEX_TEST_LEN0_WORD];
    volatile uint32_t *range = &futex_test_words[FUTEX_TEST_RANGE_WORD];
    volatile uint32_t *foreign =
        &futex_test_words[FUTEX_TEST_FOREIGN_WORD];
    volatile uint32_t *free_word =
        &futex_test_words[FUTEX_TEST_FREE_WORD];
    volatile uint32_t *unaligned =
        (volatile uint32_t *)((uintptr_t)range + 2u);
    int woken;

    if (futex_test_set(word, 501u | FUTEX_WAITERS) != 0 ||
        futex_test_set(spare, 0) != 0 ||
        futex_test_set(len0, 0) != 0 ||
        futex_test_set(range, 503) != 0 ||
        futex_test_set(foreign, 0x77u) != 0 ||
        futex_test_set(free_word, 0) != 0) {
        return futex_test_fail("robust_init");
    }
    if (futex_robust_register(511, 0, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("robust_register_null");
    }

    if (futex_wait_enqueue(word, 501u | FUTEX_WAITERS, 301, 501,
                           FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("robust_enqueue_301");
    }
    if (futex_wait_enqueue(word, 501u | FUTEX_WAITERS, 302, 501,
                           FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("robust_enqueue_302");
    }
    if (futex_address_depth(word) != 2) {
        return futex_test_fail("robust_depth_before");
    }

    if (futex_robust_register(501, (uintptr_t)word, 2) != 0) {
        return futex_test_fail("robust_register");
    }
    if (futex_robust_add(501, word) != 0) {
        return futex_test_fail("robust_add_word");
    }
    if (futex_robust_add(501, word) != 0) {
        return futex_test_fail("robust_dedup");
    }
    if (futex_robust_add(501, spare) != 0) {
        return futex_test_fail("robust_add_spare");
    }
    if (futex_robust_register(501, (uintptr_t)spare, 1) != -FUTEX_EBUSY) {
        return futex_test_fail("robust_reregister_busy");
    }

    woken = futex_robust_cleanup(501);
    if (woken != 2) {
        return futex_test_fail("robust_woken");
    }
    if (futex_address_depth(word) != 0) {
        return futex_test_fail("robust_depth_after");
    }
    if (futex_test_expect(word,
                          FUTEX_OWNER_DIED | FUTEX_WAITERS,
                          "robust_owner_died") != 0) {
        return -1;
    }
    if (futex_test_expect(spare, 0, "robust_free_untouched") != 0) {
        return -1;
    }
    if (futex_robust_cleanup(501) != -FUTEX_ESRCH) {
        return futex_test_fail("robust_twice");
    }

    if (futex_robust_register(502, (uintptr_t)len0, 0) != 0) {
        return futex_test_fail("robust_register_len0");
    }
    if (futex_robust_add(502, len0) != -FUTEX_EINVAL) {
        return futex_test_fail("robust_len0_add");
    }
    if (futex_robust_cleanup(502) != -FUTEX_ESRCH) {
        return futex_test_fail("robust_len0_cleanup");
    }
    if (futex_robust_register(506, (uintptr_t)range + 2u, 1) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("robust_register_unaligned");
    }
    if (futex_robust_register(507, (uintptr_t)range,
                              FUTEX_MAX_ROBUST_ENTRIES + 1u) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("robust_register_oversize");
    }

    if (futex_robust_register(503, (uintptr_t)range, 1) != 0) {
        return futex_test_fail("robust_register_range");
    }
    if (futex_robust_add(503, word) != -FUTEX_EINVAL) {
        return futex_test_fail("robust_add_outside");
    }
    if (futex_robust_add(503, unaligned) != -FUTEX_EINVAL) {
        return futex_test_fail("robust_add_unaligned");
    }
    if (futex_robust_add(503, range) != 0) {
        return futex_test_fail("robust_add_range");
    }
    if (futex_robust_register(503, (uintptr_t)foreign, 1) != -FUTEX_EBUSY) {
        return futex_test_fail("robust_reregister_range");
    }
    if (futex_robust_cleanup(503) != 0) {
        return futex_test_fail("robust_range_cleanup");
    }
    if (futex_test_expect(range,
                          FUTEX_OWNER_DIED,
                          "robust_range_owner_died") != 0) {
        return -1;
    }

    if (futex_test_set(foreign, 0x77u) != 0 ||
        futex_test_set(free_word, 0) != 0) {
        return futex_test_fail("robust_foreign_init");
    }
    if (futex_wait_enqueue(foreign, 0x77u, 305, 999,
                           FUTEX_BITSET_MATCH_ANY) != 0) {
        return futex_test_fail("robust_foreign_enqueue");
    }
    if (futex_robust_register(504, (uintptr_t)foreign, 1) != 0) {
        return futex_test_fail("robust_register_foreign");
    }
    if (futex_robust_add(504, foreign) != 0) {
        return futex_test_fail("robust_add_foreign");
    }
    if (futex_robust_cleanup(504) != 0) {
        return futex_test_fail("robust_foreign_cleanup");
    }
    if (futex_test_expect(foreign, 0x77u,
                          "robust_foreign_untouched") != 0) {
        return -1;
    }
    if (futex_address_depth(foreign) != 1) {
        return futex_test_fail("robust_foreign_not_woken");
    }
    if (futex_test_set(foreign, 0) != 0) {
        return futex_test_fail("robust_foreign_release");
    }
    if (futex_wake(foreign, 1, FUTEX_BITSET_MATCH_ANY) != 1) {
        return futex_test_fail("robust_foreign_release_wake");
    }

    if (futex_robust_register(505, (uintptr_t)free_word, 1) != 0) {
        return futex_test_fail("robust_register_free");
    }
    if (futex_robust_add(505, free_word) != 0) {
        return futex_test_fail("robust_add_free");
    }
    if (futex_robust_cleanup(505) != 0) {
        return futex_test_fail("robust_free_cleanup");
    }
    if (futex_test_expect(free_word, 0, "robust_free_untouched_cleanup") !=
        0) {
        return -1;
    }

    if (futex_robust_register(508, (uintptr_t)range, 2) != 0) {
        return futex_test_fail("robust_register_entry_range");
    }
    if (futex_robust_add(508, (volatile uint32_t *)((uintptr_t)range + 4u)) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("robust_add_non_entry");
    }
    if (futex_robust_cleanup(508) != -FUTEX_ESRCH) {
        return futex_test_fail("robust_non_entry_cleanup");
    }

    if (futex_robust_register(509, (uintptr_t)word, 1) != 0) {
        return futex_test_fail("robust_register_full");
    }
    if (futex_robust_add(509, word) != 0) {
        return futex_test_fail("robust_add_full_first");
    }
    if (futex_robust_add(509, word) != 0) {
        return futex_test_fail("robust_add_full_dedup");
    }
    if (futex_robust_cleanup(509) != 0) {
        return futex_test_fail("robust_full_cleanup");
    }

    if (futex_robust_register(510, (uintptr_t)range + 4u, 1) !=
        -FUTEX_EINVAL) {
        return futex_test_fail("robust_register_half_aligned");
    }

    serial_puts("RBOS_L3_FUTEX_ROBUST_OK CLEANED=2 WOKEN=");
    serial_write_hex((uint64_t)woken);
    serial_puts(" WORD=");
    serial_write_hex((uint64_t)(FUTEX_OWNER_DIED | FUTEX_WAITERS));
    serial_puts("\n");

    return 0;
}

static int futex_test_pi(void)
{
    volatile uint32_t *word = &futex_test_words[FUTEX_TEST_PI_WORD];
    struct futex_pi_mutex mutex;
    uint32_t value = 0;

    memset(&mutex, 0, sizeof(mutex));

    if (futex_test_set(word, 0) != 0) {
        return futex_test_fail("pi_word_init");
    }
    if (futex_pi_init(&mutex, word) != 0) {
        return futex_test_fail("pi_init");
    }
    if (futex_pi_init(&mutex, word) != -FUTEX_EBUSY) {
        return futex_test_fail("pi_reinit_live");
    }
    if (mutex.owner_base_priority != SCHED_PRIORITY_NORMAL ||
        mutex.owner_priority != SCHED_PRIORITY_NORMAL) {
        return futex_test_fail("pi_init_priority");
    }
    if (futex_pi_lock(&mutex, 0, 4, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("pi_lock_zero_tid");
    }
    if (futex_pi_lock(&mutex, FUTEX_TID_MASK + 1u, 4, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("pi_lock_large_tid");
    }
    if (futex_pi_unlock(&mutex, 0) != -FUTEX_EINVAL) {
        return futex_test_fail("pi_unlock_zero_tid");
    }
    if (futex_pi_lock(&mutex, 601, 4, 2) != -FUTEX_EINVAL) {
        return futex_test_fail("pi_block_invalid_high");
    }
    if (futex_pi_lock(&mutex, 601, 4, -1) != -FUTEX_EINVAL) {
        return futex_test_fail("pi_block_invalid_negative");
    }
    if (futex_pi_lock(&mutex, 601, 4, 0) != 0) {
        return futex_test_fail("pi_lock");
    }
    if (futex_test_get(word, &value) != 0 || value != 601 ||
        mutex.owner_tid != 601) {
        return futex_test_fail("pi_owner");
    }
    if (futex_pi_lock(&mutex, 601, 4, 0) != -FUTEX_EDEADLK) {
        return futex_test_fail("pi_deadlock");
    }
    if (futex_pi_lock(&mutex, 602, 6, 0) != -FUTEX_EAGAIN) {
        return futex_test_fail("pi_contend_low");
    }
    if (mutex.owner_priority != 4) {
        return futex_test_fail("pi_low_no_boost");
    }
    if (mutex.waiter_count != 0) {
        return futex_test_fail("pi_trylock_low_phantom");
    }
    if (futex_pi_lock(&mutex, 603, 1, 0) != -FUTEX_EAGAIN) {
        return futex_test_fail("pi_contend_high");
    }
    if (mutex.owner_priority != 4) {
        return futex_test_fail("pi_trylock_no_boost");
    }
    if (mutex.waiter_count != 0) {
        return futex_test_fail("pi_trylock_high_phantom");
    }
    if (futex_pi_lock(&mutex, 604, 1, 1) != -FUTEX_ESRCH) {
        return futex_test_fail("pi_block_failure");
    }
    if (mutex.owner_priority != 4) {
        return futex_test_fail("pi_block_failure_boost_leak");
    }
    if (mutex.waiter_count != 0) {
        return futex_test_fail("pi_block_failure_phantom");
    }

    if (mmap_mprotect(futex_test_space,
                      (void *)((uintptr_t)futex_test_words &
                               ~(MMAP_PAGE_SIZE - 1ULL)),
                      MMAP_PAGE_SIZE, MMAP_PROT_READ) != 0) {
        return futex_test_fail("pi_readonly_map");
    }
    if (futex_pi_unlock(&mutex, 601) != -FUTEX_EINVAL) {
        return futex_test_fail("pi_unlock_readonly");
    }
    if (mutex.owner_tid != 601 || mutex.owner_priority != 4) {
        return futex_test_fail("pi_unlock_readonly_owner");
    }
    if (futex_test_get(word, &value) != 0 || value != 601) {
        return futex_test_fail("pi_unlock_readonly_word");
    }
    if (mmap_mprotect(futex_test_space,
                      (void *)((uintptr_t)futex_test_words &
                               ~(MMAP_PAGE_SIZE - 1ULL)),
                      MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE) != 0) {
        return futex_test_fail("pi_writable_map");
    }

    if (futex_pi_unlock(&mutex, 601) != 0) {
        return futex_test_fail("pi_unlock_no_phantom");
    }
    if (futex_test_get(word, &value) != 0 || value != 0 ||
        mutex.owner_tid != 0) {
        return futex_test_fail("pi_unlocked");
    }
    if (futex_pi_unlock(&mutex, 602) != -FUTEX_EPERM) {
        return futex_test_fail("pi_eperm");
    }
    if (futex_pi_destroy(&mutex) != 0) {
        return futex_test_fail("pi_destroy");
    }
    if (futex_pi_init(&mutex, word) != 0) {
        return futex_test_fail("pi_reinit_after_destroy");
    }
    if (futex_pi_destroy(&mutex) != 0) {
        return futex_test_fail("pi_destroy_again");
    }

    serial_puts("RBOS_L3_FUTEX_PI_OK PHANTOM=0 WORD=");
    serial_write_hex((uint64_t)value);
    serial_puts("\n");

    return 0;
}

int futex_selftest(void)
{
    const struct futex_stats *futex_stats;

    if (futex_test_begin() != 0) {
        return -1;
    }
    if (futex_test_hash() != 0) {
        return -1;
    }
    if (futex_test_invalid() != 0) {
        return -1;
    }
    if (futex_test_wait_wake() != 0) {
        return -1;
    }
    if (futex_test_pool_exhaustion() != 0) {
        return -1;
    }
    if (futex_test_wake_order() != 0) {
        return -1;
    }
    if (futex_test_address_space() != 0) {
        return -1;
    }
    if (futex_test_robust() != 0) {
        return -1;
    }
    if (futex_test_pi() != 0) {
        return -1;
    }
    if (futex_test_end() != 0) {
        return -1;
    }

    futex_stats = futex_get_stats();
    serial_puts("RBOS_L3_FUTEX_SELFTEST_OK WAITS=");
    serial_write_hex(futex_stats->waits);
    serial_puts(" WAKES=");
    serial_write_hex(futex_stats->wakes);
    serial_puts(" COLLISIONS=");
    serial_write_hex(futex_stats->hash_collisions);
    serial_puts(" ROBUST=");
    serial_write_hex(futex_stats->robust_cleanups);
    serial_puts(" ROBUST_WOKEN=");
    serial_write_hex(futex_stats->robust_woken);
    serial_puts(" PI_BOOSTS=");
    serial_write_hex(futex_stats->pi_boosted);
    serial_puts(" PI_HANDOFFS=");
    serial_write_hex(futex_stats->pi_handoffs);
    serial_puts("\n");
    serial_flush();

    return 0;
}
