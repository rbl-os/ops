#ifndef RBOS_SCHED_FUTEX_H
#define RBOS_SCHED_FUTEX_H

#include <stdint.h>

#include "smp.h"

#define FUTEX_HASH_BUCKETS 64
#define FUTEX_MAX_WAITERS 32
#define FUTEX_MAX_ROBUST_LISTS 16
#define FUTEX_MAX_ROBUST_ENTRIES 8
#define FUTEX_MAX_PI_MUTEX_WAITERS 16
#define FUTEX_MAX_PI_MUTEXES 16

#define FUTEX_WAIT 0
#define FUTEX_WAKE 1
#define FUTEX_LOCK_PI 6
#define FUTEX_UNLOCK_PI 7
#define FUTEX_WAIT_BITSET 9
#define FUTEX_WAKE_BITSET 10

#define FUTEX_BITSET_MATCH_ANY 0xFFFFFFFFu

#define FUTEX_OWNER_DIED 0x40000000u
#define FUTEX_WAITERS 0x80000000u
#define FUTEX_TID_MASK 0x3FFFFFFFu

#define FUTEX_OK 0
#define FUTEX_EPERM 1
#define FUTEX_ESRCH 3
#define FUTEX_EAGAIN 11
#define FUTEX_ENOMEM 12
#define FUTEX_EINVAL 22
#define FUTEX_EDEADLK 35
#define FUTEX_EINTR 4
#define FUTEX_EBUSY 16

struct futex_waiter {
    int used;
    int queued;
    int blocking;
    int woken;
    uintptr_t uaddr;
    uint32_t space_id;
    uint32_t tid;
    uint32_t pid;
    uint32_t bitset;
    struct futex_waiter *next;
};

struct futex_bucket {
    struct smp_spinlock lock;
    struct futex_waiter *head;
    struct futex_waiter *tail;
    uint32_t depth;
    uint64_t waits;
    uint64_t wakes;
};

struct futex_robust_entry {
    uintptr_t uaddr;
};

struct futex_robust_list {
    int used;
    int pid;
    uint32_t space_id;
    uintptr_t head;
    uint32_t len;
    uint32_t count;
    struct futex_robust_entry entries[FUTEX_MAX_ROBUST_ENTRIES];
};

struct futex_pi_waiter {
    int used;
    int queued;
    int blocking;
    int woken;
    int interrupted;
    uint32_t tid;
    uint32_t pid;
    int priority;
    struct futex_pi_waiter *next;
};

struct futex_pi_mutex {
    struct smp_spinlock lock;
    int used;
    volatile uint32_t *word;
    uint32_t space_id;
    uint32_t owner_tid;
    int owner_base_priority;
    int owner_priority;
    struct futex_pi_waiter *waiters;
    uint32_t waiter_count;
    uint64_t handoffs;
    uint64_t boosts;
};

struct futex_stats {
    uint64_t waits;
    uint64_t wakes;
    uint64_t hash_collisions;
    uint64_t robust_cleanups;
    uint64_t robust_woken;
    uint64_t pi_locks;
    uint64_t pi_unlocks;
    uint64_t pi_boosted;
    uint64_t pi_deboosted;
    uint64_t pi_handoffs;
};

int futex_init(void);
uint32_t futex_hash_index(uintptr_t uaddr);
uint32_t futex_bucket_depth(volatile uint32_t *uaddr);
uint32_t futex_address_depth(volatile uint32_t *uaddr);
uint32_t futex_address_depth_in_space(volatile uint32_t *uaddr,
                                      uint32_t space_id);

int futex_wait(volatile uint32_t *uaddr, uint32_t expected, uint32_t bitset);
int futex_wait_enqueue(volatile uint32_t *uaddr, uint32_t expected,
                       uint32_t tid, uint32_t pid, uint32_t bitset);
int futex_wait_enqueue_in_space(volatile uint32_t *uaddr, uint32_t expected,
                                uint32_t tid, uint32_t pid, uint32_t bitset,
                                uint32_t space_id);
int futex_wait_cancel(volatile uint32_t *uaddr, uint32_t tid, uint32_t pid);
int futex_wake(volatile uint32_t *uaddr, uint32_t count, uint32_t bitset);
int futex_wake_in_space(volatile uint32_t *uaddr, uint32_t count,
                        uint32_t bitset, uint32_t space_id);
int futex_wake_collect(volatile uint32_t *uaddr, uint32_t count,
                       uint32_t bitset, uint32_t *woken_tids,
                       uint32_t capacity);

int futex_robust_register(int pid, uintptr_t head, uint32_t len);
int futex_robust_add(int pid, volatile uint32_t *uaddr);
int futex_robust_cleanup(int pid);
int futex_task_exit(uint32_t pid, uint32_t tid);
int futex_interrupt_pid(uint32_t pid);

int futex_pi_init(struct futex_pi_mutex *mutex, volatile uint32_t *word);
int futex_pi_destroy(struct futex_pi_mutex *mutex);
int futex_pi_lock(struct futex_pi_mutex *mutex, uint32_t tid, int priority,
                  int block);
int futex_pi_unlock(struct futex_pi_mutex *mutex, uint32_t tid);

const struct futex_stats *futex_get_stats(void);

#endif
