#include "futex.h"

#include "memutil.h"
#include "mmap.h"
#include "sched.h"
#include "uaccess.h"

static struct futex_bucket buckets[FUTEX_HASH_BUCKETS];
static struct futex_waiter waiter_pool[FUTEX_MAX_WAITERS];
static struct smp_spinlock waiter_pool_lock;

static struct futex_robust_list robust_lists[FUTEX_MAX_ROBUST_LISTS];
static struct smp_spinlock robust_lock;

static struct futex_pi_waiter pi_waiter_pool[FUTEX_MAX_PI_MUTEX_WAITERS];
static struct smp_spinlock pi_waiter_pool_lock;

static struct futex_pi_mutex *pi_mutexes[FUTEX_MAX_PI_MUTEXES];
static struct smp_spinlock pi_registry_lock;

static struct futex_stats stats;
static int futex_ready;

static void futex_pi_interrupt_pid(uint32_t pid);
static void futex_pi_owner_exit(uint32_t tid);

#define FUTEX_USER_CAS_RETRIES 1024u

static int futex_uaddr_aligned(const volatile uint32_t *uaddr)
{
    return uaddr != 0 && (((uintptr_t)uaddr & (sizeof(uint32_t) - 1u)) == 0);
}

static uint32_t futex_current_space_id(void)
{
    struct mmap_space *space = mmap_current_space_get();

    return space == 0 ? 0u : space->id;
}

static int futex_tid_authorized(uint32_t tid)
{
    if (tid == 0 || tid > FUTEX_TID_MASK) {
        return 0;
    }
    if (sched_current_tid() == 0) {
        return 1;
    }

    return tid == sched_current_tid();
}

static int futex_pid_authorized(int pid)
{
    if (pid <= 0 || (uint32_t)pid > FUTEX_TID_MASK) {
        return 0;
    }
    if (sched_current_tid() == 0) {
        return 1;
    }

    return (uint32_t)pid == sched_current_pid();
}

static int futex_user_prefault(volatile uint32_t *uaddr, int write)
{
    if (futex_uaddr_aligned(uaddr) == 0) {
        return -1;
    }

    return mmap_user_range(0, (void *)(uintptr_t)uaddr, sizeof(uint32_t),
                           write, 1);
}

static int futex_user_load_u32(volatile uint32_t *uaddr, uint32_t *value)
{
    uint64_t lock_flags;
    uint64_t user_flags;

    if (value == 0 || futex_uaddr_aligned(uaddr) == 0) {
        return -1;
    }
    if (mmap_user_range_lock(0, (void *)(uintptr_t)uaddr, sizeof(uint32_t), 0,
                             1, &lock_flags) != 0) {
        return -1;
    }

    user_flags = uaccess_user_enter();
    *value = __atomic_load_n(uaddr, __ATOMIC_ACQUIRE);
    uaccess_user_leave(user_flags);
    mmap_user_range_unlock(lock_flags);
    return 0;
}

static int futex_user_store_u32(volatile uint32_t *uaddr, uint32_t value)
{
    uint64_t lock_flags;
    uint64_t user_flags;

    if (futex_uaddr_aligned(uaddr) == 0) {
        return -1;
    }
    if (mmap_user_range_lock(0, (void *)(uintptr_t)uaddr, sizeof(uint32_t), 1,
                             1, &lock_flags) != 0) {
        return -1;
    }

    user_flags = uaccess_user_enter();
    __atomic_store_n(uaddr, value, __ATOMIC_RELEASE);
    uaccess_user_leave(user_flags);
    mmap_user_range_unlock(lock_flags);
    return 0;
}

static int futex_user_mark_owner_died(volatile uint32_t *uaddr, uint32_t pid)
{
    uint64_t lock_flags;
    uint64_t user_flags;
    uint32_t value;
    int owned = 0;

    if (futex_uaddr_aligned(uaddr) == 0) {
        return -1;
    }
    if (mmap_user_range_lock(0, (void *)(uintptr_t)uaddr, sizeof(uint32_t), 1,
                             1, &lock_flags) != 0) {
        return -1;
    }

    user_flags = uaccess_user_enter();
    for (uint32_t retry = 0; retry < FUTEX_USER_CAS_RETRIES; ++retry) {
        uint32_t replacement;

        value = __atomic_load_n(uaddr, __ATOMIC_ACQUIRE);
        if ((value & FUTEX_TID_MASK) != (pid & FUTEX_TID_MASK)) {
            break;
        }

        replacement = (value & ~FUTEX_TID_MASK) | FUTEX_OWNER_DIED;
        if (__atomic_compare_exchange_n(uaddr, &value, replacement, 0,
                                        __ATOMIC_ACQ_REL,
                                        __ATOMIC_ACQUIRE)) {
            owned = 1;
            break;
        }
    }
    uaccess_user_leave(user_flags);
    mmap_user_range_unlock(lock_flags);

    if (owned != 0) {
        return 1;
    }
    if ((value & FUTEX_TID_MASK) == (pid & FUTEX_TID_MASK)) {
        return -1;
    }
    return 0;
}

uint32_t futex_hash_index(uintptr_t uaddr)
{
    uint64_t key = (uint64_t)uaddr;

    key ^= key >> 17;
    key *= 0x9E3779B97F4A7C15ULL;
    key ^= key >> 29;

    return (uint32_t)(key & (uint64_t)(FUTEX_HASH_BUCKETS - 1));
}

static struct futex_waiter *waiter_alloc(void)
{
    struct futex_waiter *waiter = 0;
    uint64_t flags = smp_spin_lock_irqsave(&waiter_pool_lock);

    for (uint32_t index = 0; index < FUTEX_MAX_WAITERS; ++index) {
        if (waiter_pool[index].used == 0) {
            waiter = &waiter_pool[index];
            memset(waiter, 0, sizeof(*waiter));
            waiter->used = 1;
            break;
        }
    }

    smp_spin_unlock_irqrestore(&waiter_pool_lock, flags);
    return waiter;
}

static void waiter_free(struct futex_waiter *waiter)
{
    uint64_t flags;

    if (waiter == 0) {
        return;
    }

    flags = smp_spin_lock_irqsave(&waiter_pool_lock);
    memset(waiter, 0, sizeof(*waiter));
    smp_spin_unlock_irqrestore(&waiter_pool_lock, flags);
}

static void bucket_append_locked(struct futex_bucket *bucket,
                                 struct futex_waiter *waiter)
{
    waiter->next = 0;
    if (bucket->tail != 0) {
        bucket->tail->next = waiter;
    } else {
        bucket->head = waiter;
    }
    bucket->tail = waiter;
    bucket->depth++;
}

static void bucket_remove_locked(struct futex_bucket *bucket,
                                 struct futex_waiter *waiter)
{
    struct futex_waiter *prev = 0;
    struct futex_waiter *cur = bucket->head;

    while (cur != 0) {
        if (cur == waiter) {
            if (prev != 0) {
                prev->next = cur->next;
            } else {
                bucket->head = cur->next;
            }
            if (bucket->tail == cur) {
                bucket->tail = prev;
            }
            if (bucket->depth > 0) {
                bucket->depth--;
            }
            cur->queued = 0;
            cur->next = 0;
            return;
        }
        prev = cur;
        cur = cur->next;
    }
}

static void waiter_requeue_woken(struct futex_bucket *bucket,
                                 struct futex_waiter *waiter)
{
    uint64_t flags = smp_spin_lock_irqsave(&bucket->lock);

    if (bucket->wakes > 0) {
        bucket->wakes--;
    }
    if (waiter->queued == 0) {
        __atomic_store_n(&waiter->woken, 0, __ATOMIC_RELEASE);
        waiter->queued = 1;
        bucket_append_locked(bucket, waiter);
    }

    smp_spin_unlock_irqrestore(&bucket->lock, flags);
    __atomic_sub_fetch(&stats.wakes, 1, __ATOMIC_RELAXED);
}

int futex_init(void)
{
    memset(buckets, 0, sizeof(buckets));
    memset(waiter_pool, 0, sizeof(waiter_pool));
    memset(robust_lists, 0, sizeof(robust_lists));
    memset(pi_waiter_pool, 0, sizeof(pi_waiter_pool));
    memset(pi_mutexes, 0, sizeof(pi_mutexes));
    memset(&stats, 0, sizeof(stats));
    waiter_pool_lock.value = 0;
    robust_lock.value = 0;
    pi_waiter_pool_lock.value = 0;
    pi_registry_lock.value = 0;
    futex_ready = 1;

    return 0;
}

uint32_t futex_bucket_depth(volatile uint32_t *uaddr)
{
    struct futex_bucket *bucket;
    struct futex_waiter *cur;
    uint32_t depth = 0;
    uint64_t flags;

    if (uaddr == 0) {
        return 0;
    }

    bucket = &buckets[futex_hash_index((uintptr_t)uaddr)];
    flags = smp_spin_lock_irqsave(&bucket->lock);
    for (cur = bucket->head; cur != 0; cur = cur->next) {
        if (cur->uaddr == (uintptr_t)uaddr) {
            depth++;
        }
    }
    smp_spin_unlock_irqrestore(&bucket->lock, flags);

    return depth;
}

uint32_t futex_address_depth_in_space(volatile uint32_t *uaddr,
                                      uint32_t space_id)
{
    struct futex_bucket *bucket;
    struct futex_waiter *cur;
    uint32_t depth = 0;
    uint64_t flags;

    if (uaddr == 0) {
        return 0;
    }

    bucket = &buckets[futex_hash_index((uintptr_t)uaddr)];
    flags = smp_spin_lock_irqsave(&bucket->lock);
    for (cur = bucket->head; cur != 0; cur = cur->next) {
        if (cur->uaddr == (uintptr_t)uaddr && cur->space_id == space_id) {
            depth++;
        }
    }
    smp_spin_unlock_irqrestore(&bucket->lock, flags);

    return depth;
}

uint32_t futex_address_depth(volatile uint32_t *uaddr)
{
    return futex_address_depth_in_space(uaddr, futex_current_space_id());
}

int futex_wait_enqueue_in_space(volatile uint32_t *uaddr, uint32_t expected,
                                uint32_t tid, uint32_t pid, uint32_t bitset,
                                uint32_t space_id)
{
    struct futex_bucket *bucket;
    struct futex_waiter *waiter;
    uint64_t flags;
    uint32_t value;

    if (futex_ready == 0 || futex_uaddr_aligned(uaddr) == 0 || bitset == 0 ||
        tid == 0 || tid > FUTEX_TID_MASK || pid == 0 ||
        pid > FUTEX_TID_MASK) {
        return -FUTEX_EINVAL;
    }
    if (sched_current_tid() != 0 &&
        (tid != sched_current_tid() || pid != sched_current_pid() ||
         space_id != futex_current_space_id())) {
        return -FUTEX_EINVAL;
    }
    if (futex_user_prefault(uaddr, 0) != 0) {
        return -FUTEX_EINVAL;
    }

    bucket = &buckets[futex_hash_index((uintptr_t)uaddr)];
    flags = smp_spin_lock_irqsave(&bucket->lock);

    if (futex_user_load_u32(uaddr, &value) != 0) {
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        return -FUTEX_EINVAL;
    }
    if (value != expected) {
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        return -FUTEX_EAGAIN;
    }

    waiter = waiter_alloc();
    if (waiter == 0) {
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        return -FUTEX_ENOMEM;
    }

    waiter->uaddr = (uintptr_t)uaddr;
    waiter->space_id = space_id;
    waiter->tid = tid;
    waiter->pid = pid;
    waiter->bitset = bitset;
    waiter->blocking = 0;
    waiter->queued = 1;

    if (bucket->depth != 0) {
        __atomic_add_fetch(&stats.hash_collisions, 1, __ATOMIC_RELAXED);
    }
    bucket_append_locked(bucket, waiter);
    bucket->waits++;
    __atomic_add_fetch(&stats.waits, 1, __ATOMIC_RELAXED);

    smp_spin_unlock_irqrestore(&bucket->lock, flags);
    return 0;
}

int futex_wait_enqueue(volatile uint32_t *uaddr, uint32_t expected,
                       uint32_t tid, uint32_t pid, uint32_t bitset)
{
    return futex_wait_enqueue_in_space(uaddr, expected, tid, pid, bitset,
                                       futex_current_space_id());
}

int futex_wait_cancel(volatile uint32_t *uaddr, uint32_t tid, uint32_t pid)
{
    struct futex_bucket *bucket;
    struct futex_waiter *prev = 0;
    struct futex_waiter *cur;
    struct futex_waiter *removed = 0;
    uint32_t space_id = futex_current_space_id();
    uint64_t flags;

    if (futex_ready == 0 || futex_uaddr_aligned(uaddr) == 0 || tid == 0 ||
        tid > FUTEX_TID_MASK || pid == 0 || pid > FUTEX_TID_MASK) {
        return -FUTEX_EINVAL;
    }
    if (sched_current_tid() != 0 &&
        (tid != sched_current_tid() || pid != sched_current_pid())) {
        return -FUTEX_EINVAL;
    }

    bucket = &buckets[futex_hash_index((uintptr_t)uaddr)];
    flags = smp_spin_lock_irqsave(&bucket->lock);

    cur = bucket->head;
    while (cur != 0) {
        if (cur->uaddr == (uintptr_t)uaddr && cur->space_id == space_id &&
            cur->tid == tid && cur->pid == pid && cur->blocking == 0) {
            if (prev != 0) {
                prev->next = cur->next;
            } else {
                bucket->head = cur->next;
            }
            if (bucket->tail == cur) {
                bucket->tail = prev;
            }
            if (bucket->depth > 0) {
                bucket->depth--;
            }
            if (bucket->waits > 0) {
                bucket->waits--;
            }
            cur->queued = 0;
            cur->next = 0;
            removed = cur;
            break;
        }
        prev = cur;
        cur = cur->next;
    }

    smp_spin_unlock_irqrestore(&bucket->lock, flags);

    if (removed == 0) {
        return 0;
    }
    __atomic_sub_fetch(&stats.waits, 1, __ATOMIC_RELAXED);
    waiter_free(removed);
    return 1;
}

int futex_wait(volatile uint32_t *uaddr, uint32_t expected, uint32_t bitset)
{
    struct futex_bucket *bucket;
    struct futex_waiter *waiter;
    uint32_t tid;
    uint32_t pid;
    uint32_t space_id;
    uint64_t flags;
    uint32_t value;
    int result;

    if (futex_ready == 0 || futex_uaddr_aligned(uaddr) == 0 || bitset == 0) {
        return -FUTEX_EINVAL;
    }

    tid = sched_current_tid();
    pid = sched_current_pid();
    if (tid == 0 || tid > FUTEX_TID_MASK || pid == 0 ||
        pid > FUTEX_TID_MASK) {
        return -FUTEX_ESRCH;
    }
    space_id = futex_current_space_id();

    if (futex_user_prefault(uaddr, 0) != 0) {
        return -FUTEX_EINVAL;
    }

    bucket = &buckets[futex_hash_index((uintptr_t)uaddr)];
    flags = smp_spin_lock_irqsave(&bucket->lock);

    if (futex_user_load_u32(uaddr, &value) != 0) {
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        return -FUTEX_EINVAL;
    }
    if (value != expected) {
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        return -FUTEX_EAGAIN;
    }

    waiter = waiter_alloc();
    if (waiter == 0) {
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        return -FUTEX_ENOMEM;
    }

    waiter->uaddr = (uintptr_t)uaddr;
    waiter->space_id = space_id;
    waiter->tid = tid;
    waiter->pid = pid;
    waiter->bitset = bitset;
    waiter->blocking = 1;
    waiter->queued = 1;

    if (bucket->depth != 0) {
        __atomic_add_fetch(&stats.hash_collisions, 1, __ATOMIC_RELAXED);
    }
    bucket_append_locked(bucket, waiter);
    bucket->waits++;
    __atomic_add_fetch(&stats.waits, 1, __ATOMIC_RELAXED);

    if (sched_current_tid() != tid || sched_block_begin() != 0) {
        bucket_remove_locked(bucket, waiter);
        smp_spin_unlock_irqrestore(&bucket->lock, flags);
        waiter_free(waiter);
        return -FUTEX_ESRCH;
    }

    smp_spin_unlock(&bucket->lock);
    sched_block_commit();
    sched_irq_restore(flags);

    result = __atomic_load_n(&waiter->woken, __ATOMIC_ACQUIRE) != 0
                 ? FUTEX_OK
                 : -FUTEX_EINTR;

    if (result != FUTEX_OK) {
        uint64_t recheck = sched_irq_save();

        smp_spin_lock(&bucket->lock);
        if (waiter->queued != 0) {
            bucket_remove_locked(bucket, waiter);
        }
        smp_spin_unlock(&bucket->lock);
        sched_irq_restore(recheck);
    }

    waiter_free(waiter);
    return result;
}

static int futex_wake_core(volatile uint32_t *uaddr, uint32_t count,
                           uint32_t bitset, uint32_t space_id,
                           uint32_t *woken_tids, uint32_t capacity)
{
    struct futex_bucket *bucket;
    struct futex_waiter *woken[FUTEX_MAX_WAITERS];
    uint32_t wake_tids[FUTEX_MAX_WAITERS];
    int wake_blocking[FUTEX_MAX_WAITERS];
    struct futex_waiter *prev;
    struct futex_waiter *cur;
    uint32_t woken_count = 0;
    int delivered = 0;
    uint64_t flags;

    if (futex_ready == 0 || futex_uaddr_aligned(uaddr) == 0 || bitset == 0) {
        return -FUTEX_EINVAL;
    }
    if (count == 0) {
        return 0;
    }

    bucket = &buckets[futex_hash_index((uintptr_t)uaddr)];
    flags = smp_spin_lock_irqsave(&bucket->lock);

    prev = 0;
    cur = bucket->head;
    while (cur != 0 && woken_count < count) {
        if (cur->uaddr == (uintptr_t)uaddr &&
            cur->space_id == space_id &&
            (cur->bitset & bitset) != 0) {
            if (prev != 0) {
                prev->next = cur->next;
            } else {
                bucket->head = cur->next;
            }
            if (bucket->tail == cur) {
                bucket->tail = prev;
            }
            if (bucket->depth > 0) {
                bucket->depth--;
            }

            cur->queued = 0;
            __atomic_store_n(&cur->woken, 1, __ATOMIC_RELEASE);
            woken[woken_count] = cur;
            wake_tids[woken_count] = cur->tid;
            wake_blocking[woken_count] = cur->blocking;
            if (woken_tids != 0 && woken_count < capacity) {
                woken_tids[woken_count] = cur->tid;
            }
            woken_count++;

            bucket->wakes++;
            __atomic_add_fetch(&stats.wakes, 1, __ATOMIC_RELAXED);
            cur = prev != 0 ? prev->next : bucket->head;
        } else {
            prev = cur;
            cur = cur->next;
        }
    }

    smp_spin_unlock_irqrestore(&bucket->lock, flags);

    for (uint32_t index = 0; index < woken_count; ++index) {
        if (wake_blocking[index] != 0) {
            if (sched_wake_tid(wake_tids[index]) == 0) {
                delivered++;
            } else if (sched_tid_is_blocked(wake_tids[index]) != 0) {
                waiter_requeue_woken(bucket, woken[index]);
            } else {
                /*
                 * The waiter is no longer blocked: it still owns its waiter
                 * record and will free it after observing the wakeup.  Freeing
                 * it here would race with that task and cause a double free.
                 */
                delivered++;
            }
        } else {
            waiter_free(woken[index]);
            delivered++;
        }
    }

    return delivered;
}

int futex_wake(volatile uint32_t *uaddr, uint32_t count, uint32_t bitset)
{
    return futex_wake_core(uaddr, count, bitset, futex_current_space_id(),
                           0, 0);
}

int futex_wake_in_space(volatile uint32_t *uaddr, uint32_t count,
                        uint32_t bitset, uint32_t space_id)
{
    if (sched_current_tid() != 0 &&
        space_id != futex_current_space_id()) {
        return -FUTEX_EINVAL;
    }

    return futex_wake_core(uaddr, count, bitset, space_id, 0, 0);
}

int futex_wake_collect(volatile uint32_t *uaddr, uint32_t count,
                       uint32_t bitset, uint32_t *woken_tids,
                       uint32_t capacity)
{
    if (woken_tids == 0) {
        if (capacity != 0) {
            return -FUTEX_EINVAL;
        }
    } else if (capacity < count) {
        return -FUTEX_EINVAL;
    }

    return futex_wake_core(uaddr, count, bitset, futex_current_space_id(),
                           woken_tids, capacity);
}

int futex_robust_register(int pid, uintptr_t head, uint32_t len)
{
    struct futex_robust_list *list = 0;
    uint64_t flags;
    uint64_t range_flags;

    if (futex_ready == 0 || futex_pid_authorized(pid) == 0 ||
        len > FUTEX_MAX_ROBUST_ENTRIES || head == 0) {
        return -FUTEX_EINVAL;
    }
    if ((head & (sizeof(struct futex_robust_entry) - 1u)) != 0) {
        return -FUTEX_EINVAL;
    }
    if (len != 0) {
        uintptr_t span;

        if ((uint64_t)len >
                (uint64_t)(UINTPTR_MAX - head) /
                    (uint64_t)sizeof(struct futex_robust_entry)) {
            return -FUTEX_EINVAL;
        }
        span = (uintptr_t)len * sizeof(struct futex_robust_entry);
        if (mmap_user_range_lock(0, (void *)head, (size_t)span, 0, 1,
                                 &range_flags) != 0) {
            return -FUTEX_EINVAL;
        }
        mmap_user_range_unlock(range_flags);
    }

    flags = smp_spin_lock_irqsave(&robust_lock);

    for (uint32_t index = 0; index < FUTEX_MAX_ROBUST_LISTS; ++index) {
        if (robust_lists[index].used != 0 && robust_lists[index].pid == pid) {
            list = &robust_lists[index];
            break;
        }
    }
    if (list != 0 && list->count != 0) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_EBUSY;
    }
    if (list == 0) {
        for (uint32_t index = 0; index < FUTEX_MAX_ROBUST_LISTS; ++index) {
            if (robust_lists[index].used == 0) {
                list = &robust_lists[index];
                break;
            }
        }
    }

    if (list == 0) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_ENOMEM;
    }

    memset(list, 0, sizeof(*list));
    list->used = 1;
    list->pid = pid;
    list->space_id = futex_current_space_id();
    list->head = head;
    list->len = len;
    list->count = 0;

    smp_spin_unlock_irqrestore(&robust_lock, flags);
    return 0;
}

int futex_robust_add(int pid, volatile uint32_t *uaddr)
{
    struct futex_robust_list *list = 0;
    uint64_t flags;
    uintptr_t head;
    uintptr_t addr;
    uintptr_t span;
    uintptr_t offset;

    if (futex_ready == 0 || futex_pid_authorized(pid) == 0 ||
        futex_uaddr_aligned(uaddr) == 0) {
        return -FUTEX_EINVAL;
    }
    if (futex_user_prefault(uaddr, 1) != 0) {
        return -FUTEX_EINVAL;
    }

    flags = smp_spin_lock_irqsave(&robust_lock);

    for (uint32_t index = 0; index < FUTEX_MAX_ROBUST_LISTS; ++index) {
        if (robust_lists[index].used != 0 && robust_lists[index].pid == pid) {
            list = &robust_lists[index];
            break;
        }
    }

    if (list == 0) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_ESRCH;
    }
    if (list->len == 0 || list->head == 0) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_EINVAL;
    }
    if (list->space_id != futex_current_space_id()) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_EINVAL;
    }

    head = list->head;
    addr = (uintptr_t)uaddr;
    span = (uintptr_t)list->len * sizeof(struct futex_robust_entry);
    if (span > UINTPTR_MAX - head || addr < head) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_EINVAL;
    }
    offset = addr - head;
    if (offset >= span ||
        (offset % sizeof(struct futex_robust_entry)) != 0) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_EINVAL;
    }

    for (uint32_t index = 0; index < list->count; ++index) {
        if (list->entries[index].uaddr == addr) {
            smp_spin_unlock_irqrestore(&robust_lock, flags);
            return 0;
        }
    }

    if (list->count >= list->len ||
        list->count >= FUTEX_MAX_ROBUST_ENTRIES) {
        smp_spin_unlock_irqrestore(&robust_lock, flags);
        return -FUTEX_EINVAL;
    }

    list->entries[list->count].uaddr = addr;
    list->count++;

    smp_spin_unlock_irqrestore(&robust_lock, flags);
    return 0;
}

static void futex_robust_forget(int pid)
{
    uint64_t flags;

    if (futex_ready == 0 || pid <= 0) {
        return;
    }

    flags = smp_spin_lock_irqsave(&robust_lock);
    for (uint32_t index = 0; index < FUTEX_MAX_ROBUST_LISTS; ++index) {
        if (robust_lists[index].used != 0 &&
            robust_lists[index].pid == pid) {
            memset(&robust_lists[index], 0, sizeof(robust_lists[index]));
            break;
        }
    }
    smp_spin_unlock_irqrestore(&robust_lock, flags);
}

int futex_robust_cleanup(int pid)
{
    struct futex_robust_entry entries[FUTEX_MAX_ROBUST_ENTRIES];
    uint32_t count = 0;
    uint32_t space_id = 0;
    int woken = 0;
    uint64_t flags;

    if (futex_ready == 0 || futex_pid_authorized(pid) == 0) {
        return -FUTEX_EINVAL;
    }

    flags = smp_spin_lock_irqsave(&robust_lock);

    for (uint32_t index = 0; index < FUTEX_MAX_ROBUST_LISTS; ++index) {
        if (robust_lists[index].used != 0 &&
            robust_lists[index].pid == pid) {
            if (robust_lists[index].space_id != futex_current_space_id()) {
                smp_spin_unlock_irqrestore(&robust_lock, flags);
                return -FUTEX_EINVAL;
            }
            count = robust_lists[index].count;
            space_id = robust_lists[index].space_id;
            memcpy(entries, robust_lists[index].entries,
                   (size_t)count * sizeof(entries[0]));
            memset(&robust_lists[index], 0, sizeof(robust_lists[index]));
            break;
        }
    }

    smp_spin_unlock_irqrestore(&robust_lock, flags);

    if (count == 0) {
        return -FUTEX_ESRCH;
    }

    for (uint32_t index = 0; index < count; ++index) {
        volatile uint32_t *word =
            (volatile uint32_t *)entries[index].uaddr;

        if (futex_user_mark_owner_died(word, (uint32_t)pid) != 0) {
            woken += futex_wake_in_space(word, 0xFFFFFFFFu,
                                         FUTEX_BITSET_MATCH_ANY, space_id);
        }
    }

    __atomic_add_fetch(&stats.robust_cleanups, 1, __ATOMIC_RELAXED);
    __atomic_add_fetch(&stats.robust_woken, (uint64_t)woken,
                       __ATOMIC_RELAXED);

    return woken;
}

static void futex_purge_tid_waiters(uint32_t tid)
{
    struct futex_waiter *removed[FUTEX_MAX_WAITERS];
    uint32_t removed_count = 0;

    if (tid == 0) {
        return;
    }

    for (uint32_t bucket_index = 0; bucket_index < FUTEX_HASH_BUCKETS;
         ++bucket_index) {
        struct futex_bucket *bucket = &buckets[bucket_index];
        struct futex_waiter *prev = 0;
        struct futex_waiter *cur;
        uint64_t flags = smp_spin_lock_irqsave(&bucket->lock);

        cur = bucket->head;
        while (cur != 0 && removed_count < FUTEX_MAX_WAITERS) {
            if (cur->tid == tid) {
                struct futex_waiter *next = cur->next;

                if (prev != 0) {
                    prev->next = next;
                } else {
                    bucket->head = next;
                }
                if (bucket->tail == cur) {
                    bucket->tail = prev;
                }
                if (bucket->depth > 0) {
                    bucket->depth--;
                }
                cur->queued = 0;
                cur->next = 0;
                removed[removed_count++] = cur;
                cur = next;
            } else {
                prev = cur;
                cur = cur->next;
            }
        }

        smp_spin_unlock_irqrestore(&bucket->lock, flags);
    }

    for (uint32_t index = 0; index < removed_count; ++index) {
        waiter_free(removed[index]);
    }
}

int futex_task_exit(uint32_t pid, uint32_t tid)
{
    int woken = 0;

    if (futex_ready == 0) {
        return -FUTEX_EINVAL;
    }

    if (pid != 0) {
        int result = futex_robust_cleanup((int)pid);

        if (result > 0) {
            woken = result;
        }
        futex_robust_forget((int)pid);
    }

    futex_pi_owner_exit(tid);
    futex_purge_tid_waiters(tid);
    return woken;
}

int futex_interrupt_pid(uint32_t pid)
{
    struct futex_waiter *removed[FUTEX_MAX_WAITERS];
    uint32_t removed_count = 0;

    if (futex_ready == 0 || pid == 0) {
        return 0;
    }

    for (uint32_t bucket_index = 0; bucket_index < FUTEX_HASH_BUCKETS;
         ++bucket_index) {
        struct futex_bucket *bucket = &buckets[bucket_index];
        struct futex_waiter *prev = 0;
        struct futex_waiter *cur;
        uint64_t flags = smp_spin_lock_irqsave(&bucket->lock);

        cur = bucket->head;
        while (cur != 0 && removed_count < FUTEX_MAX_WAITERS) {
            struct futex_waiter *next = cur->next;

            if (cur->pid == pid && cur->blocking != 0) {
                if (prev != 0) {
                    prev->next = next;
                } else {
                    bucket->head = next;
                }
                if (bucket->tail == cur) {
                    bucket->tail = prev;
                }
                if (bucket->depth > 0) {
                    bucket->depth--;
                }
                cur->queued = 0;
                cur->next = 0;
                removed[removed_count++] = cur;
                cur = next;
            } else {
                prev = cur;
                cur = next;
            }
        }

        smp_spin_unlock_irqrestore(&bucket->lock, flags);
    }

    for (uint32_t index = 0; index < removed_count; ++index) {
        struct futex_waiter *waiter = removed[index];

        if (sched_wake_tid(waiter->tid) != 0 &&
            sched_tid_is_blocked(waiter->tid) != 0) {
            struct futex_bucket *bucket =
                &buckets[futex_hash_index(waiter->uaddr)];
            uint64_t flags = smp_spin_lock_irqsave(&bucket->lock);

            if (waiter->queued == 0) {
                waiter->next = 0;
                waiter->queued = 1;
                bucket_append_locked(bucket, waiter);
            }
            smp_spin_unlock_irqrestore(&bucket->lock, flags);
        }
    }

    futex_pi_interrupt_pid(pid);

    return (int)removed_count;
}

static struct futex_pi_waiter *pi_waiter_alloc(void)
{
    struct futex_pi_waiter *waiter = 0;
    uint64_t flags = smp_spin_lock_irqsave(&pi_waiter_pool_lock);

    for (uint32_t index = 0; index < FUTEX_MAX_PI_MUTEX_WAITERS; ++index) {
        if (pi_waiter_pool[index].used == 0) {
            waiter = &pi_waiter_pool[index];
            memset(waiter, 0, sizeof(*waiter));
            waiter->used = 1;
            break;
        }
    }

    smp_spin_unlock_irqrestore(&pi_waiter_pool_lock, flags);
    return waiter;
}

static void pi_waiter_free(struct futex_pi_waiter *waiter)
{
    uint64_t flags;

    if (waiter == 0) {
        return;
    }

    flags = smp_spin_lock_irqsave(&pi_waiter_pool_lock);
    memset(waiter, 0, sizeof(*waiter));
    smp_spin_unlock_irqrestore(&pi_waiter_pool_lock, flags);
}

static void pi_queue_remove_locked(struct futex_pi_mutex *mutex,
                                   struct futex_pi_waiter *waiter)
{
    struct futex_pi_waiter *prev = 0;
    struct futex_pi_waiter *cur = mutex->waiters;

    while (cur != 0) {
        if (cur == waiter) {
            if (prev != 0) {
                prev->next = cur->next;
            } else {
                mutex->waiters = cur->next;
            }
            if (mutex->waiter_count > 0) {
                mutex->waiter_count--;
            }
            cur->queued = 0;
            cur->next = 0;
            return;
        }
        prev = cur;
        cur = cur->next;
    }
}

static int pi_desired_priority_locked(struct futex_pi_mutex *mutex)
{
    struct futex_pi_waiter *cur;
    int desired = mutex->owner_base_priority;

    for (cur = mutex->waiters; cur != 0; cur = cur->next) {
        if (cur->priority < desired) {
            desired = cur->priority;
        }
    }

    return desired;
}

static void pi_recompute_priority_locked(struct futex_pi_mutex *mutex)
{
    int desired;
    int previous;

    if (mutex->owner_tid == 0) {
        return;
    }

    desired = pi_desired_priority_locked(mutex);
    previous = mutex->owner_priority;
    if (desired == previous) {
        return;
    }

    mutex->owner_priority = desired;
    if (desired < previous) {
        mutex->boosts++;
        __atomic_add_fetch(&stats.pi_boosted, 1, __ATOMIC_RELAXED);
    } else {
        __atomic_add_fetch(&stats.pi_deboosted, 1, __ATOMIC_RELAXED);
    }
    (void)sched_set_priority(mutex->owner_tid, desired);
}

static int pi_registry_add_locked(struct futex_pi_mutex *mutex)
{
    for (uint32_t index = 0; index < FUTEX_MAX_PI_MUTEXES; ++index) {
        if (pi_mutexes[index] == mutex) {
            return 0;
        }
    }

    for (uint32_t index = 0; index < FUTEX_MAX_PI_MUTEXES; ++index) {
        if (pi_mutexes[index] == 0) {
            pi_mutexes[index] = mutex;
            return 0;
        }
    }

    return -1;
}

static void pi_registry_remove_locked(struct futex_pi_mutex *mutex)
{
    for (uint32_t index = 0; index < FUTEX_MAX_PI_MUTEXES; ++index) {
        if (pi_mutexes[index] == mutex) {
            pi_mutexes[index] = 0;
            return;
        }
    }
}

int futex_pi_init(struct futex_pi_mutex *mutex, volatile uint32_t *word)
{
    uint64_t flags;

    if (futex_ready == 0 || mutex == 0 || futex_uaddr_aligned(word) == 0) {
        return -FUTEX_EINVAL;
    }

    flags = smp_spin_lock_irqsave(&pi_registry_lock);

    if (mutex->used != 0) {
        smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
        return -FUTEX_EBUSY;
    }
    if (pi_registry_add_locked(mutex) != 0) {
        smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
        return -FUTEX_ENOMEM;
    }

    memset(mutex, 0, sizeof(*mutex));
    mutex->used = 1;
    mutex->word = word;
    mutex->lock.value = 0;
    mutex->owner_base_priority = SCHED_PRIORITY_NORMAL;
    mutex->owner_priority = SCHED_PRIORITY_NORMAL;

    smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
    return 0;
}

int futex_pi_destroy(struct futex_pi_mutex *mutex)
{
    uint64_t flags;

    if (futex_ready == 0 || mutex == 0) {
        return -FUTEX_EINVAL;
    }

    flags = smp_spin_lock_irqsave(&pi_registry_lock);

    if (mutex->used == 0) {
        smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
        return -FUTEX_ESRCH;
    }
    if (mutex->owner_tid != 0 || mutex->waiters != 0) {
        smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
        return -FUTEX_EBUSY;
    }

    pi_registry_remove_locked(mutex);
    mutex->used = 0;
    mutex->word = 0;

    smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
    return 0;
}

int futex_pi_lock(struct futex_pi_mutex *mutex, uint32_t tid, int priority,
                  int block)
{
    struct futex_pi_waiter *waiter;
    struct futex_pi_waiter **link;
    uint64_t flags;
    int result;

    if (futex_ready == 0 || mutex == 0 || mutex->used == 0 ||
        mutex->word == 0 || tid == 0 || tid > FUTEX_TID_MASK ||
        priority < 0 || priority >= SCHED_PRIORITIES) {
        return -FUTEX_EINVAL;
    }
    if (futex_tid_authorized(tid) == 0) {
        return -FUTEX_EPERM;
    }
    if (block != 0 && block != 1) {
        return -FUTEX_EINVAL;
    }
    if (futex_user_prefault(mutex->word, 1) != 0) {
        return -FUTEX_EINVAL;
    }

    flags = smp_spin_lock_irqsave(&mutex->lock);

    if (mutex->owner_tid == 0) {
        mutex->owner_tid = tid;
        mutex->owner_base_priority = priority;
        mutex->owner_priority = priority;
        if (futex_user_store_u32(mutex->word, tid) != 0) {
            mutex->owner_tid = 0;
            mutex->owner_base_priority = SCHED_PRIORITY_NORMAL;
            mutex->owner_priority = SCHED_PRIORITY_NORMAL;
            smp_spin_unlock_irqrestore(&mutex->lock, flags);
            return -FUTEX_EINVAL;
        }
        __atomic_add_fetch(&stats.pi_locks, 1, __ATOMIC_RELAXED);
        smp_spin_unlock_irqrestore(&mutex->lock, flags);
        return FUTEX_OK;
    }

    if (mutex->owner_tid == tid) {
        smp_spin_unlock_irqrestore(&mutex->lock, flags);
        return -FUTEX_EDEADLK;
    }

    if (block == 0) {
        smp_spin_unlock_irqrestore(&mutex->lock, flags);
        return -FUTEX_EAGAIN;
    }

    waiter = pi_waiter_alloc();
    if (waiter == 0) {
        smp_spin_unlock_irqrestore(&mutex->lock, flags);
        return -FUTEX_ENOMEM;
    }

    waiter->tid = tid;
    waiter->pid = sched_current_pid();
    waiter->priority = priority;
    waiter->blocking = 1;
    waiter->queued = 1;

    link = &mutex->waiters;
    while (*link != 0 && (*link)->priority <= priority) {
        link = &(*link)->next;
    }
    waiter->next = *link;
    *link = waiter;
    mutex->waiter_count++;

    pi_recompute_priority_locked(mutex);

    if (sched_current_tid() != tid || sched_block_begin() != 0) {
        pi_queue_remove_locked(mutex, waiter);
        pi_recompute_priority_locked(mutex);
        smp_spin_unlock_irqrestore(&mutex->lock, flags);
        pi_waiter_free(waiter);
        return -FUTEX_ESRCH;
    }

    smp_spin_unlock(&mutex->lock);
    sched_block_commit();
    sched_irq_restore(flags);

    result = __atomic_load_n(&waiter->woken, __ATOMIC_ACQUIRE) != 0
                 ? FUTEX_OK
                 : -FUTEX_EINTR;

    if (result != FUTEX_OK) {
        uint64_t recheck = sched_irq_save();

        smp_spin_lock(&mutex->lock);
        if (waiter->queued != 0) {
            pi_queue_remove_locked(mutex, waiter);
            pi_recompute_priority_locked(mutex);
        }
        smp_spin_unlock(&mutex->lock);
        sched_irq_restore(recheck);
    }

    pi_waiter_free(waiter);
    return result;
}

int futex_pi_unlock(struct futex_pi_mutex *mutex, uint32_t tid)
{
    struct futex_pi_waiter *chosen = 0;
    uint32_t wake_tid = 0;
    uint64_t flags;
    int result = 0;
    int old_base_priority;

    if (futex_ready == 0 || mutex == 0 || mutex->used == 0 ||
        mutex->word == 0 || tid == 0 || tid > FUTEX_TID_MASK) {
        return -FUTEX_EINVAL;
    }
    if (futex_tid_authorized(tid) == 0) {
        return -FUTEX_EPERM;
    }
    if (futex_user_prefault(mutex->word, 1) != 0) {
        return -FUTEX_EINVAL;
    }

    flags = smp_spin_lock_irqsave(&mutex->lock);

    if (mutex->owner_tid != tid) {
        smp_spin_unlock_irqrestore(&mutex->lock, flags);
        return -FUTEX_EPERM;
    }

    old_base_priority = mutex->owner_base_priority;

    for (;;) {
        struct futex_pi_waiter *best = mutex->waiters;
        struct futex_pi_waiter *next;

        if (best == 0) {
            if (futex_user_store_u32(mutex->word, 0) != 0) {
                smp_spin_unlock_irqrestore(&mutex->lock, flags);
                return -FUTEX_EINVAL;
            }
            if (mutex->owner_priority != mutex->owner_base_priority) {
                __atomic_add_fetch(&stats.pi_deboosted, 1, __ATOMIC_RELAXED);
            }
            (void)sched_set_priority(tid, mutex->owner_base_priority);
            mutex->owner_tid = 0;
            mutex->owner_base_priority = SCHED_PRIORITY_NORMAL;
            mutex->owner_priority = SCHED_PRIORITY_NORMAL;
            result = 0;
            break;
        }

        next = best->next;
        mutex->waiters = next;
        if (mutex->waiter_count > 0) {
            mutex->waiter_count--;
        }
        best->queued = 0;
        best->next = 0;

        if (best->blocking == 0) {
            pi_waiter_free(best);
            continue;
        }
        if (sched_tid_is_blocked(best->tid) == 0) {
            continue;
        }

        if (futex_user_store_u32(mutex->word, best->tid) != 0) {
            best->next = mutex->waiters;
            mutex->waiters = best;
            best->queued = 1;
            mutex->waiter_count++;
            smp_spin_unlock_irqrestore(&mutex->lock, flags);
            return -FUTEX_EINVAL;
        }

        if (mutex->owner_priority != mutex->owner_base_priority) {
            __atomic_add_fetch(&stats.pi_deboosted, 1, __ATOMIC_RELAXED);
        }
        (void)sched_set_priority(tid, mutex->owner_base_priority);

        __atomic_store_n(&best->woken, 1, __ATOMIC_RELEASE);
        mutex->owner_tid = best->tid;
        mutex->owner_base_priority = best->priority;
        mutex->owner_priority = best->priority;

        mutex->handoffs++;
        __atomic_add_fetch(&stats.pi_handoffs, 1, __ATOMIC_RELAXED);
        result = (int)best->tid;
        wake_tid = best->tid;
        chosen = best;
        break;
    }

    __atomic_add_fetch(&stats.pi_unlocks, 1, __ATOMIC_RELAXED);
    smp_spin_unlock_irqrestore(&mutex->lock, flags);

    if (chosen != 0 && sched_wake_tid(wake_tid) != 0) {
        if (sched_tid_is_blocked(wake_tid) != 0) {
            uint64_t recheck = sched_irq_save();

            smp_spin_lock(&mutex->lock);
            if (chosen->queued == 0) {
                chosen->woken = 0;
                chosen->queued = 1;
                chosen->next = mutex->waiters;
                mutex->waiters = chosen;
                mutex->waiter_count++;
            }
            mutex->owner_tid = tid;
            mutex->owner_base_priority = old_base_priority;
            mutex->owner_priority = old_base_priority;
            pi_recompute_priority_locked(mutex);
            (void)futex_user_store_u32(mutex->word, tid);
            smp_spin_unlock(&mutex->lock);
            sched_irq_restore(recheck);

            return -FUTEX_EAGAIN;
        }

        /*
         * The target is no longer blocked; it still owns its pi waiter and
         * will free it after consuming the handoff.  Never free it here.
         */
    }

    return result;
}

static uint32_t pi_registry_snapshot(struct futex_pi_mutex **mutexes)
{
    uint32_t count = 0;
    uint64_t flags = smp_spin_lock_irqsave(&pi_registry_lock);

    for (uint32_t index = 0; index < FUTEX_MAX_PI_MUTEXES; ++index) {
        if (pi_mutexes[index] != 0) {
            mutexes[count++] = pi_mutexes[index];
        }
    }

    smp_spin_unlock_irqrestore(&pi_registry_lock, flags);
    return count;
}

static void pi_requeue_woken(struct futex_pi_mutex *mutex,
                             struct futex_pi_waiter *waiter)
{
    uint64_t flags = smp_spin_lock_irqsave(&mutex->lock);

    if (mutex->used != 0 && waiter->queued == 0) {
        waiter->woken = 0;
        waiter->queued = 1;
        waiter->next = mutex->waiters;
        mutex->waiters = waiter;
        mutex->waiter_count++;
        pi_recompute_priority_locked(mutex);
    }

    smp_spin_unlock_irqrestore(&mutex->lock, flags);
}

static void futex_pi_interrupt_pid(uint32_t pid)
{
    struct futex_pi_mutex *mutexes[FUTEX_MAX_PI_MUTEXES];
    uint32_t mutex_count;

    if (futex_ready == 0 || pid == 0) {
        return;
    }

    mutex_count = pi_registry_snapshot(mutexes);

    for (uint32_t mutex_index = 0; mutex_index < mutex_count; ++mutex_index) {
        struct futex_pi_mutex *mutex = mutexes[mutex_index];
        struct futex_pi_waiter *removed[FUTEX_MAX_PI_MUTEX_WAITERS];
        uint32_t removed_count = 0;
        struct futex_pi_waiter *prev = 0;
        struct futex_pi_waiter *cur;
        uint64_t flags = smp_spin_lock_irqsave(&mutex->lock);

        if (mutex->used == 0) {
            smp_spin_unlock_irqrestore(&mutex->lock, flags);
            continue;
        }

        cur = mutex->waiters;
        while (cur != 0 && removed_count < FUTEX_MAX_PI_MUTEX_WAITERS) {
            struct futex_pi_waiter *next = cur->next;

            if (cur->pid == pid && cur->blocking != 0) {
                if (prev != 0) {
                    prev->next = next;
                } else {
                    mutex->waiters = next;
                }
                if (mutex->waiter_count > 0) {
                    mutex->waiter_count--;
                }
                cur->queued = 0;
                cur->next = 0;
                removed[removed_count++] = cur;
                cur = next;
            } else {
                prev = cur;
                cur = next;
            }
        }

        if (removed_count != 0) {
            pi_recompute_priority_locked(mutex);
        }
        smp_spin_unlock_irqrestore(&mutex->lock, flags);

        for (uint32_t index = 0; index < removed_count; ++index) {
            struct futex_pi_waiter *waiter = removed[index];

            if (sched_wake_tid(waiter->tid) != 0 &&
                sched_tid_is_blocked(waiter->tid) != 0) {
                pi_requeue_woken(mutex, waiter);
            }
        }
    }
}

static void futex_pi_owner_exit(uint32_t tid)
{
    struct futex_pi_mutex *mutexes[FUTEX_MAX_PI_MUTEXES];
    uint32_t mutex_count;

    if (futex_ready == 0 || tid == 0) {
        return;
    }

    mutex_count = pi_registry_snapshot(mutexes);

    for (uint32_t mutex_index = 0; mutex_index < mutex_count; ++mutex_index) {
        struct futex_pi_mutex *mutex = mutexes[mutex_index];
        struct futex_pi_waiter *removed[FUTEX_MAX_PI_MUTEX_WAITERS];
        uint32_t removed_count = 0;
        uint64_t flags = smp_spin_lock_irqsave(&mutex->lock);

        if (mutex->used == 0 || mutex->owner_tid != tid) {
            smp_spin_unlock_irqrestore(&mutex->lock, flags);
            continue;
        }

        (void)futex_user_mark_owner_died(mutex->word, tid);

        mutex->owner_tid = 0;
        mutex->owner_base_priority = SCHED_PRIORITY_NORMAL;
        mutex->owner_priority = SCHED_PRIORITY_NORMAL;

        while (mutex->waiters != 0 &&
               removed_count < FUTEX_MAX_PI_MUTEX_WAITERS) {
            struct futex_pi_waiter *waiter = mutex->waiters;

            mutex->waiters = waiter->next;
            if (mutex->waiter_count > 0) {
                mutex->waiter_count--;
            }
            waiter->queued = 0;
            waiter->woken = 0;
            waiter->next = 0;
            removed[removed_count++] = waiter;
        }

        smp_spin_unlock_irqrestore(&mutex->lock, flags);

        for (uint32_t index = 0; index < removed_count; ++index) {
            struct futex_pi_waiter *waiter = removed[index];

            if (sched_wake_tid(waiter->tid) != 0 &&
                sched_tid_is_blocked(waiter->tid) != 0) {
                pi_requeue_woken(mutex, waiter);
            }
        }
    }
}

const struct futex_stats *futex_get_stats(void)
{
    return &stats;
}
