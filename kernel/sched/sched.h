#ifndef RBOS_SCHED_SCHED_H
#define RBOS_SCHED_SCHED_H

#include <stdint.h>
#include <stddef.h>

#define SCHED_MAX_FIBERS 24
#define SCHED_WORKERS 4
#define SCHED_PRIORITIES 8
#define SCHED_DEFAULT_QUANTUM 2
#define SCHED_STACK_BYTES 16384
#define SCHED_PRIORITY_HIGH 0
#define SCHED_PRIORITY_NORMAL 4
#define SCHED_PRIORITY_LOW 7
#define SCHED_TIMER_HZ 100

enum sched_state {
    SCHED_READY = 0,
    SCHED_RUNNING = 1,
    SCHED_BLOCKED = 2,
    SCHED_SLEEPING = 3,
    SCHED_TERMINATED = 4,
    SCHED_STOPPED = 5
};

struct sched_tcb {
    uint32_t tid;
    uint32_t pid;
    uint32_t parent_pid;
    int uid;
    char name[16];
    int priority;
    uint64_t quantum;
    uint64_t remaining;
    enum sched_state state;
    uint32_t worker;
    void (*entry)(void *arg);
    void *arg;
    uint64_t rsp;
    uintptr_t stack_base;
    size_t stack_size;
    uint64_t cpu_ticks;
    uint64_t total_ticks;
    uint64_t wake_tick;
    int used;
};

struct sched_stats {
    uint64_t ticks;
    uint64_t context_switches;
    uint64_t preemptions;
    uint64_t yields;
    uint64_t spawns;
    uint64_t exits;
    uint64_t wakes;
    uint64_t steals;
    uint32_t current_tid;
};

int sched_init(void);
int sched_spawn(const char *name, int priority, uint64_t quantum,
                void (*entry)(void *arg), void *arg);
int sched_spawn_on(const char *name, int priority, uint64_t quantum,
                   void (*entry)(void *arg), void *arg, uint32_t worker);
int sched_spawn_cred_on(const char *name, int priority, uint64_t quantum,
                        void (*entry)(void *arg), void *arg, uint32_t worker,
                        int uid);
int sched_set_uid(uint32_t tid, int uid);
void sched_start(void) __attribute__((noreturn));
void sched_yield(void);
void sched_exit(void) __attribute__((noreturn));
int sched_block_begin(void);
void sched_block_commit(void);
int sched_wake_tid(uint32_t tid);
int sched_tid_is_blocked(uint32_t tid);
int sched_set_priority(uint32_t tid, int priority);
int sched_get_priority(uint32_t tid);
void sched_irq_dispatch(uint64_t vector);
void sched_fiber_entry(void) __attribute__((noreturn));
uint64_t sched_ticks(void);
uint32_t sched_current_tid(void);
uint32_t sched_current_pid(void);
int sched_user_fault(uint64_t addr, uint64_t error_code);
const struct sched_stats *sched_get_stats(void);
uint64_t sched_irq_save(void);
void sched_irq_restore(uint64_t flags);

#endif
