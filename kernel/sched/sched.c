#include "sched.h"
#include "chase_lev.h"
#include "futex.h"
#include "heap.h"
#include "io.h"
#include "memutil.h"
#include "serial.h"
#include "signal.h"

#define PIC1_CMD 0x20
#define PIC1_DATA 0x21
#define PIC2_CMD 0xA0
#define PIC2_DATA 0xA1
#define PIC_EOI 0x20
#define PIT_CHANNEL0 0x40
#define PIT_COMMAND 0x43
#define PIT_BASE_HZ 1193182ULL

extern void sched_switch_context(uint64_t *old_rsp, uint64_t *new_rsp);
extern void fiber_entry_trampoline(void);

static struct sched_tcb tasks[SCHED_MAX_FIBERS];
static struct cl_deque runq[SCHED_WORKERS][SCHED_PRIORITIES];
static uint8_t idle_stack[SCHED_STACK_BYTES] __attribute__((aligned(16)));
static struct sched_tcb *current;
static uint32_t current_worker;
static uint32_t steal_cursor;
static uint32_t next_pid;
static uint64_t bootstrap_rsp;
static int sched_ready;
static struct sched_stats stats;

static void io_wait(void)
{
    outb(0x80, 0);
}

static void pic_remap(void)
{
    outb(PIC1_CMD, 0x11);
    io_wait();
    outb(PIC2_CMD, 0x11);
    io_wait();
    outb(PIC1_DATA, 0x20);
    io_wait();
    outb(PIC2_DATA, 0x28);
    io_wait();
    outb(PIC1_DATA, 0x04);
    io_wait();
    outb(PIC2_DATA, 0x02);
    io_wait();
    outb(PIC1_DATA, 0x01);
    io_wait();
    outb(PIC2_DATA, 0x01);
    io_wait();

    outb(PIC1_DATA, 0xFE);
    outb(PIC2_DATA, 0xFF);
}

static void pit_init(void)
{
    uint64_t divisor = PIT_BASE_HZ / SCHED_TIMER_HZ;

    if (divisor == 0) {
        divisor = 1;
    }
    if (divisor > 0xFFFF) {
        divisor = 0xFFFF;
    }

    outb(PIT_COMMAND, 0x36);
    outb(PIT_CHANNEL0, (uint8_t)(divisor & 0xFF));
    outb(PIT_CHANNEL0, (uint8_t)((divisor >> 8) & 0xFF));
}

uint64_t sched_irq_save(void)
{
    uint64_t flags;

    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) : : "memory");
    return flags;
}

void sched_irq_restore(uint64_t flags)
{
    __asm__ volatile("pushq %0; popfq" : : "r"(flags) : "memory", "cc");
}

static void setup_initial_stack(struct sched_tcb *tcb)
{
    uintptr_t top = (tcb->stack_base + tcb->stack_size) & ~(uintptr_t)0xF;
    uint64_t *stack = (uint64_t *)top;

    *--stack = (uint64_t)(uintptr_t)fiber_entry_trampoline;
    *--stack = 0;
    *--stack = 0;
    *--stack = 0;
    *--stack = 0;
    *--stack = 0;
    *--stack = 0;

    tcb->rsp = (uint64_t)(uintptr_t)stack;
}

static int runq_push(struct sched_tcb *tcb)
{
    if (tcb->worker >= SCHED_WORKERS || tcb->priority < 0 ||
        tcb->priority >= SCHED_PRIORITIES) {
        return -1;
    }

    return cl_push(&runq[tcb->worker][tcb->priority], tcb);
}

static struct sched_tcb *pick_from_worker(uint32_t worker, int steal)
{
    for (int priority = 0; priority < SCHED_PRIORITIES; ++priority) {
        struct cl_deque *deque = &runq[worker][priority];
        struct sched_tcb *tcb = steal ? (struct sched_tcb *)cl_steal(deque)
                                      : (struct sched_tcb *)cl_pop(deque);

        if (tcb != 0) {
            if (steal) {
                stats.steals++;
            }
            return tcb;
        }
    }

    return 0;
}

static struct sched_tcb *pick_next(void)
{
    struct sched_tcb *tcb = pick_from_worker(current_worker, 0);
    uint32_t base;

    if (tcb != 0) {
        return tcb;
    }

    base = (current_worker + steal_cursor) % SCHED_WORKERS;

    for (uint32_t offset = 1; offset < SCHED_WORKERS; ++offset) {
        uint32_t worker = (base + offset) % SCHED_WORKERS;

        tcb = pick_from_worker(worker, 1);
        if (tcb != 0) {
            steal_cursor = (steal_cursor + 1U) % SCHED_WORKERS;
            return tcb;
        }
    }

    steal_cursor = (steal_cursor + 1U) % SCHED_WORKERS;
    return 0;
}

static int has_higher_ready(int priority)
{
    for (uint32_t worker = 0; worker < SCHED_WORKERS; ++worker) {
        for (int level = 0; level < priority; ++level) {
            if (cl_empty(&runq[worker][level]) == 0) {
                return 1;
            }
        }
    }

    return 0;
}

static void wake_sleepers(void)
{
    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];

        if (tcb->used == 0 || tcb->state != SCHED_SLEEPING) {
            continue;
        }
        if (tcb->wake_tick <= stats.ticks) {
            tcb->state = SCHED_READY;
            tcb->wake_tick = 0;
            if (runq_push(tcb) == 0) {
                stats.wakes++;
            }
        }
    }
}

static void sched_terminate_tcb(struct sched_tcb *tcb)
{
    if (tcb == 0 || tcb == &tasks[0] || tcb->state == SCHED_TERMINATED) {
        return;
    }

    (void)futex_task_exit(tcb->pid, tcb->tid);
    if (tcb->parent_pid > 0) {
        (void)signal_kill((int)tcb->parent_pid, SIGCHLD);
    }
    (void)signal_process_destroy_pid((int)tcb->pid);
    tcb->state = SCHED_TERMINATED;
    stats.exits++;
}

static int sched_deliver_current_signals(void)
{
    struct sched_tcb *cur = current;
    struct signal_process *process;
    enum signal_delivery delivery;

    if (sched_ready == 0 || cur == 0 || cur == &tasks[0] ||
        cur->state != SCHED_RUNNING) {
        return 0;
    }

    process = signal_process_lookup((int)cur->pid);
    if (process == 0) {
        return 0;
    }

    delivery = signal_deliver(process);
    switch (delivery) {
    case SIGNAL_DELIVERY_HANDLED:
        (void)signal_dispatch_handler(process);
        break;
    case SIGNAL_DELIVERY_TERMINATED:
        sched_terminate_tcb(cur);
        return 1;
    case SIGNAL_DELIVERY_STOPPED:
        cur->state = SCHED_STOPPED;
        return 1;
    default:
        break;
    }

    return 0;
}

static void wake_stopped_tasks(void)
{
    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];
        struct signal_process *process;
        enum signal_delivery delivery;

        if (tcb->used == 0 || tcb->state != SCHED_STOPPED) {
            continue;
        }

        process = signal_process_lookup((int)tcb->pid);
        if (process == 0) {
            tcb->state = SCHED_TERMINATED;
            continue;
        }

        delivery = signal_deliver(process);
        if (delivery == SIGNAL_DELIVERY_TERMINATED) {
            sched_terminate_tcb(tcb);
            continue;
        }
        if (delivery == SIGNAL_DELIVERY_CONTINUED ||
            (delivery == SIGNAL_DELIVERY_HANDLED &&
             process->last_signal == SIGCONT)) {
            if (delivery == SIGNAL_DELIVERY_HANDLED) {
                (void)signal_dispatch_handler(process);
            }
            tcb->state = SCHED_READY;
            if (runq_push(tcb) == 0) {
                stats.wakes++;
            } else {
                tcb->state = SCHED_STOPPED;
            }
        }
    }
}

static void schedule(int requeue)
{
    struct sched_tcb *prev;
    struct sched_tcb *next;

    (void)sched_deliver_current_signals();
    prev = current;

    if (prev != 0 && requeue && prev->state == SCHED_RUNNING) {
        prev->state = SCHED_READY;
        if (prev != &tasks[0]) {
            (void)runq_push(prev);
        }
    }

    current_worker = (current_worker + 1U) % SCHED_WORKERS;
    next = pick_next();

    if (next == 0) {
        next = &tasks[0];
    }

    if (next == prev) {
        next->state = SCHED_RUNNING;
        if (next->remaining == 0) {
            next->remaining = next->quantum;
        }
        return;
    }

    if (prev != 0 && prev->state == SCHED_RUNNING) {
        prev->state = SCHED_READY;
    }

    next->state = SCHED_RUNNING;
    if (next->remaining == 0) {
        next->remaining = next->quantum;
    }

    current = next;
    stats.context_switches++;
    stats.current_tid = next->tid;
    (void)signal_set_current_pid((int)next->pid);

    sched_switch_context(&prev->rsp, &next->rsp);
}

void sched_tick(void)
{
    struct sched_tcb *cur;
    int need_resched = 0;

    stats.ticks++;
    signal_tick();
    wake_stopped_tasks();
    if (sched_deliver_current_signals()) {
        schedule(0);
        return;
    }
    wake_sleepers();

    cur = current;
    if (cur != 0 && cur->state == SCHED_RUNNING) {
        cur->cpu_ticks++;
        cur->total_ticks++;
        if (cur->remaining > 0) {
            cur->remaining--;
        }

        if (cur->remaining == 0) {
            if (cur != &tasks[0]) {
                stats.preemptions++;
            }
            need_resched = 1;
        } else if (cur != &tasks[0] && has_higher_ready(cur->priority)) {
            stats.preemptions++;
            need_resched = 1;
        }
    }

    if (need_resched) {
        schedule(1);
    }
}

void sched_irq_dispatch(uint64_t vector)
{
    uint64_t irq = vector - 32;

    if (irq == 0) {
        outb(PIC1_CMD, PIC_EOI);
        sched_tick();
        return;
    }

    if (irq >= 8) {
        outb(PIC2_CMD, PIC_EOI);
    }
    outb(PIC1_CMD, PIC_EOI);
}

int sched_init(void)
{
    if (sched_ready) {
        return 0;
    }

    memset(&stats, 0, sizeof(stats));
    memset(tasks, 0, sizeof(tasks));
    current = 0;
    (void)signal_set_current_pid(0);
    current_worker = 0;
    steal_cursor = 0;
    next_pid = 1;

    for (uint32_t worker = 0; worker < SCHED_WORKERS; ++worker) {
        for (int priority = 0; priority < SCHED_PRIORITIES; ++priority) {
            if (cl_init(&runq[worker][priority], CL_DEFAULT_CAPACITY) != 0) {
                return -1;
            }
        }
    }

    struct sched_tcb *idle = &tasks[0];
    idle->used = 1;
    idle->tid = 0;
    idle->pid = 0;
    idle->uid = 0;
    idle->priority = SCHED_PRIORITY_LOW;
    idle->quantum = SCHED_DEFAULT_QUANTUM;
    idle->remaining = SCHED_DEFAULT_QUANTUM;
    idle->state = SCHED_READY;
    idle->worker = 0;
    idle->entry = 0;
    idle->arg = 0;
    idle->stack_base = (uintptr_t)idle_stack;
    idle->stack_size = SCHED_STACK_BYTES;
    setup_initial_stack(idle);

    pic_remap();
    pit_init();

    sched_ready = 1;
    return 0;
}

static int allocate_stack(struct sched_tcb *tcb)
{
    void *stack = kmalloc_aligned(SCHED_STACK_BYTES, 16);

    if (stack == 0) {
        return -1;
    }

    tcb->stack_base = (uintptr_t)stack;
    tcb->stack_size = SCHED_STACK_BYTES;
    setup_initial_stack(tcb);
    return 0;
}

int sched_spawn_on(const char *name, int priority, uint64_t quantum,
                   void (*entry)(void *arg), void *arg, uint32_t worker)
{
    return sched_spawn_cred_on(name, priority, quantum, entry, arg, worker,
                               signal_current_uid());
}

int sched_spawn_cred_on(const char *name, int priority, uint64_t quantum,
                        void (*entry)(void *arg), void *arg, uint32_t worker,
                        int uid)
{
    struct sched_tcb *tcb = 0;
    struct signal_process *process;
    uintptr_t reuse_base = 0;
    size_t reuse_size = 0;
    uint64_t flags;
    uint32_t parent_pid;
    int reuse_stack = 0;
    int tid = -1;

    if (entry == 0 || priority < 0 || priority >= SCHED_PRIORITIES ||
        worker >= SCHED_WORKERS || uid < 0) {
        return -1;
    }

    flags = sched_irq_save();

    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        if (tasks[index].used != 0 &&
            tasks[index].state == SCHED_TERMINATED) {
            tcb = &tasks[index];
            reuse_base = tcb->stack_base;
            reuse_size = tcb->stack_size;
            reuse_stack = 1;
            tid = (int)index;
            break;
        }
    }

    if (tcb == 0) {
        for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
            if (tasks[index].used == 0) {
                tcb = &tasks[index];
                tid = (int)index;
                break;
            }
        }
    }

    if (tcb == 0) {
        sched_irq_restore(flags);
        return -1;
    }

    memset(tcb, 0, sizeof(*tcb));
    tcb->used = 1;
    tcb->tid = (uint32_t)tid;
    tcb->pid = next_pid++;
    parent_pid = sched_current_pid();
    tcb->parent_pid = parent_pid;
    tcb->uid = uid;
    tcb->priority = priority;
    tcb->quantum = quantum == 0 ? SCHED_DEFAULT_QUANTUM : quantum;
    tcb->remaining = tcb->quantum;
    tcb->state = SCHED_READY;
    tcb->worker = worker;
    tcb->entry = entry;
    tcb->arg = arg;

    process = signal_process_create((int)tcb->pid);
    if (process == 0 ||
        signal_process_configure(process, uid, (int)parent_pid, 0) != 0) {
        tcb->used = 0;
        sched_irq_restore(flags);
        return -1;
    }

    if (name != 0) {
        size_t index = 0;

        while (name[index] != '\0' && index < sizeof(tcb->name) - 1) {
            tcb->name[index] = name[index];
            ++index;
        }
        tcb->name[index] = '\0';
    }

    if (reuse_stack != 0) {
        tcb->stack_base = reuse_base;
        tcb->stack_size = reuse_size;
        setup_initial_stack(tcb);
    } else if (allocate_stack(tcb) != 0) {
        tcb->used = 0;
        (void)signal_process_destroy_pid((int)tcb->pid);
        sched_irq_restore(flags);
        return -1;
    }

    if (runq_push(tcb) != 0) {
        tcb->used = 0;
        (void)signal_process_destroy_pid((int)tcb->pid);
        sched_irq_restore(flags);
        return -1;
    }

    stats.spawns++;
    sched_irq_restore(flags);
    return tid;
}

int sched_spawn(const char *name, int priority, uint64_t quantum,
                void (*entry)(void *arg), void *arg)
{
    uint32_t worker = (uint32_t)(next_pid % SCHED_WORKERS);

    return sched_spawn_on(name, priority, quantum, entry, arg, worker);
}

void sched_fiber_entry(void)
{
    struct sched_tcb *tcb = current;

    if (tcb != 0 && tcb->entry != 0) {
        tcb->entry(tcb->arg);
    }

    sched_exit();
}

void sched_yield(void)
{
    uint64_t flags = sched_irq_save();

    stats.yields++;
    schedule(1);
    sched_irq_restore(flags);
}

int sched_block_begin(void)
{
    if (current == 0 || current == &tasks[0]) {
        return -1;
    }
    if (current->state == SCHED_TERMINATED) {
        return -1;
    }

    current->state = SCHED_BLOCKED;
    return 0;
}

void sched_block_commit(void)
{
    schedule(0);
}

int sched_wake_tid(uint32_t tid)
{
    uint64_t flags = sched_irq_save();
    int result = -1;

    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];

        if (tcb->used == 0 || tcb->tid != tid) {
            continue;
        }
        if (tcb->state == SCHED_BLOCKED) {
            tcb->state = SCHED_READY;
            if (runq_push(tcb) == 0) {
                stats.wakes++;
                result = 0;
            } else {
                tcb->state = SCHED_BLOCKED;
            }
        }
        break;
    }

    sched_irq_restore(flags);
    return result;
}

int sched_tid_is_blocked(uint32_t tid)
{
    uint64_t flags = sched_irq_save();
    int result = 0;

    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];

        if (tcb->used != 0 && tcb->tid == tid &&
            tcb->state == SCHED_BLOCKED) {
            result = 1;
            break;
        }
    }

    sched_irq_restore(flags);
    return result;
}

int sched_set_priority(uint32_t tid, int priority)
{
    uint64_t flags;
    int result = -1;

    if (priority < 0 || priority >= SCHED_PRIORITIES) {
        return -1;
    }

    flags = sched_irq_save();

    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];

        if (tcb->used != 0 && tcb->tid == tid) {
            tcb->priority = priority;
            result = 0;
            break;
        }
    }

    sched_irq_restore(flags);
    return result;
}

int sched_get_priority(uint32_t tid)
{
    uint64_t flags = sched_irq_save();
    int result = -1;

    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];

        if (tcb->used != 0 && tcb->tid == tid) {
            result = tcb->priority;
            break;
        }
    }

    sched_irq_restore(flags);
    return result;
}

int sched_set_uid(uint32_t tid, int uid)
{
    uint64_t flags;
    int result = -1;

    if (uid < 0) {
        return -1;
    }

    flags = sched_irq_save();

    for (uint32_t index = 1; index < SCHED_MAX_FIBERS; ++index) {
        struct sched_tcb *tcb = &tasks[index];

        if (tcb->used != 0 && tcb->tid == tid) {
            if (signal_process_set_uid((int)tcb->pid, uid) == 0) {
                tcb->uid = uid;
                result = 0;
            }
            break;
        }
    }

    sched_irq_restore(flags);
    return result;
}

void sched_exit(void)
{
    uint64_t flags = sched_irq_save();
    struct sched_tcb *prev = current;

    sched_terminate_tcb(prev);

    schedule(0);
    sched_irq_restore(flags);

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

void sched_start(void)
{
    uint64_t flags = sched_irq_save();
    struct sched_tcb *next;

    if (sched_ready == 0) {
        serial_puts("RBOS_L3_SCHED_NOT_READY\n");
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    next = pick_next();

    if (next == 0) {
        next = &tasks[0];
    }

    next->state = SCHED_RUNNING;
    current = next;
    stats.context_switches++;
    stats.current_tid = next->tid;
    (void)signal_set_current_pid((int)next->pid);

    sched_switch_context(&bootstrap_rsp, &next->rsp);

    sched_irq_restore(flags);

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

uint64_t sched_ticks(void)
{
    return stats.ticks;
}

uint32_t sched_current_tid(void)
{
    if (current == 0) {
        return 0;
    }

    return current->tid;
}

uint32_t sched_current_pid(void)
{
    if (current == 0) {
        return 0;
    }

    return current->pid;
}

int sched_user_fault(uint64_t addr, uint64_t error_code)
{
    struct sched_tcb *victim;
    struct signal_process *process;
    enum signal_delivery delivery = SIGNAL_DELIVERY_NONE;

    if (sched_ready == 0 || current == 0 || current == &tasks[0]) {
        return -1;
    }

    victim = current;
    (void)futex_task_exit(victim->pid, victim->tid);
    process = signal_process_lookup((int)victim->pid);
    if (process == 0) {
        process = signal_process_create((int)victim->pid);
    }
    if (process != 0 && process->used != 0) {
        (void)signal_kill((int)victim->pid, SIGSEGV);
        delivery = signal_deliver(process);
        if (delivery == SIGNAL_DELIVERY_HANDLED) {
            /*
             * A registered SIGSEGV handler is allowed to observe the fault
             * before the victim is torn down.  Its saved frame cannot be
             * resumed safely from the faulting kernel path, so the task is
             * still terminated after the handler returns.
             */
            (void)signal_dispatch_handler(process);
        }
    }
    if (victim->parent_pid > 0) {
        (void)signal_kill((int)victim->parent_pid, SIGCHLD);
    }
    (void)signal_process_destroy_pid((int)victim->pid);

    serial_puts("RBOS_L3_USER_FAULT_TERMINATED PID=");
    serial_write_hex((uint64_t)victim->pid);
    serial_puts(" ADDR=");
    serial_write_hex(addr);
    serial_puts(" ERR=");
    serial_write_hex(error_code);
    serial_puts("\n");

    victim->state = SCHED_TERMINATED;
    stats.exits++;
    schedule(0);

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

const struct sched_stats *sched_get_stats(void)
{
    return &stats;
}
