#include "signal.h"

#include "futex.h"
#include "memutil.h"
#include "mmap.h"
#include "smp.h"
#include "uaccess.h"

#define SIGNAL_INT_MASK 0xFFFFFFFFULL
#define SIGNAL_VALID_MASK (((1ULL << (SIGNAL_NSIG - 1)) - 1ULL) << 1)

extern char _kernel_start[];
extern char _kernel_end[];

static struct signal_process processes[SIGNAL_MAX_PROCESSES];
static struct signal_process *current_process;
static struct signal_stats stats;
static struct smp_spinlock signal_lock;
static uint64_t signal_clock;
static uint32_t next_generation;
static int signal_ready;
static int last_error;

static int signal_fail(int error)
{
    last_error = error;
    return -error;
}

static int signal_ok(void)
{
    last_error = 0;
    return 0;
}

static int signal_pid_valid(int pid)
{
    return pid > 0 && pid <= SIGNAL_PID_MAX;
}

static int signal_in_table(const struct signal_process *process)
{
    uintptr_t base = (uintptr_t)&processes[0];
    uintptr_t limit = (uintptr_t)&processes[SIGNAL_MAX_PROCESSES];
    uintptr_t raw = (uintptr_t)process;

    if (raw < base || raw >= limit) {
        return 0;
    }

    return ((raw - base) % sizeof(struct signal_process)) == 0;
}

static int signal_entry_usable(const struct signal_process *process)
{
    return signal_in_table(process) && process->used != 0;
}

int signal_handler_is_user(const void *handler)
{
    uintptr_t raw = (uintptr_t)handler;

    if (raw == (uintptr_t)SIG_DFL || raw == (uintptr_t)SIG_IGN) {
        return 0;
    }

    return mmap_user_address(handler);
}

int signal_handler_valid_in_space(struct mmap_space *space,
                                  const void *handler)
{
    uintptr_t raw = (uintptr_t)handler;

    if (raw == (uintptr_t)SIG_DFL || raw == (uintptr_t)SIG_IGN) {
        return 1;
    }
    if (raw == (uintptr_t)SIG_ERR) {
        return 0;
    }
    if (raw >= (uintptr_t)_kernel_start && raw < (uintptr_t)_kernel_end) {
        return 0;
    }

    return mmap_user_executable_in_space(space, handler);
}

int signal_handler_valid(const void *handler)
{
    return signal_handler_valid_in_space(mmap_current_space_get(), handler);
}

static int signal_handler_valid_for(struct signal_process *process,
                                    const void *handler)
{
    struct mmap_space *space;

    if (process == 0 || process->space == 0) {
        return signal_handler_valid(handler);
    }

    space = process->space;
    return signal_handler_valid_in_space(space, handler);
}

int signal_process_bind_space(struct signal_process *process,
                              struct mmap_space *space)
{
    uint64_t flags;

    if (space != 0 && space->used == 0) {
        return signal_fail(SIGNAL_EINVAL);
    }

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (!signal_entry_usable(process)) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_ESRCH);
    }
    process->space = space;
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return signal_ok();
}

int signal_process_use_real_context(struct signal_process *process,
                                    const struct signal_context *context)
{
    uint64_t flags;

    if (context == 0) {
        return signal_fail(SIGNAL_EINVAL);
    }

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (!signal_entry_usable(process)) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_ESRCH);
    }
    process->context = *context;
    process->real_context = 1;
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return signal_ok();
}

static int signal_arg_pid(uint64_t raw)
{
    if (raw == 0 || raw > (uint64_t)SIGNAL_PID_MAX) {
        return 0;
    }

    return (int)raw;
}

static int signal_arg_signal(uint64_t raw)
{
    if (raw > (uint64_t)SIGNAL_INT_MASK || raw >= (uint64_t)SIGNAL_NSIG) {
        return 0;
    }

    return (int)raw;
}

static int signal_sigreturn_locked(struct signal_process *process,
                                   int *live_out);

static uint64_t signal_bit(int sig)
{
    if (sig <= 0 || sig >= SIGNAL_NSIG) {
        return 0;
    }

    return 1ULL << (uint32_t)sig;
}

static int first_pending(uint64_t mask)
{
    for (int sig = 1; sig < SIGNAL_NSIG; ++sig) {
        if ((mask & signal_bit(sig)) != 0) {
            return sig;
        }
    }

    return 0;
}

static enum signal_delivery default_delivery(int sig)
{
    if (sig == SIGCHLD || sig == SIGURG || sig == SIGWINCH) {
        return SIGNAL_DELIVERY_IGNORED;
    }
    if (sig == SIGCONT) {
        return SIGNAL_DELIVERY_CONTINUED;
    }
    if (sig == SIGSTOP || sig == SIGTSTP || sig == SIGTTIN || sig == SIGTTOU) {
        return SIGNAL_DELIVERY_STOPPED;
    }

    return SIGNAL_DELIVERY_TERMINATED;
}

int signal_init(void)
{
    memset(processes, 0, sizeof(processes));
    memset(&stats, 0, sizeof(stats));
    signal_lock.value = 0;
    signal_clock = 0;
    next_generation = 0;
    current_process = 0;
    last_error = 0;
    signal_ready = 1;

    return 0;
}

int signal_valid(int sig)
{
    return sig > 0 && sig < SIGNAL_NSIG;
}

int signal_catchable(int sig)
{
    if (!signal_valid(sig)) {
        return 0;
    }

    return sig != SIGKILL && sig != SIGSTOP;
}

const char *signal_name(int sig)
{
    switch (sig) {
    case SIGHUP:
        return "SIGHUP";
    case SIGINT:
        return "SIGINT";
    case SIGQUIT:
        return "SIGQUIT";
    case SIGILL:
        return "SIGILL";
    case SIGTRAP:
        return "SIGTRAP";
    case SIGABRT:
        return "SIGABRT";
    case SIGBUS:
        return "SIGBUS";
    case SIGFPE:
        return "SIGFPE";
    case SIGKILL:
        return "SIGKILL";
    case SIGUSR1:
        return "SIGUSR1";
    case SIGSEGV:
        return "SIGSEGV";
    case SIGUSR2:
        return "SIGUSR2";
    case SIGPIPE:
        return "SIGPIPE";
    case SIGALRM:
        return "SIGALRM";
    case SIGTERM:
        return "SIGTERM";
    case SIGCHLD:
        return "SIGCHLD";
    case SIGCONT:
        return "SIGCONT";
    case SIGSTOP:
        return "SIGSTOP";
    case SIGTSTP:
        return "SIGTSTP";
    case SIGTTIN:
        return "SIGTTIN";
    case SIGTTOU:
        return "SIGTTOU";
    case SIGURG:
        return "SIGURG";
    case SIGWINCH:
        return "SIGWINCH";
    default:
        return "SIG_UNKNOWN";
    }
}

static struct signal_process *signal_lookup_locked(int pid)
{
    for (uint32_t index = 0; index < SIGNAL_MAX_PROCESSES; ++index) {
        if (processes[index].used != 0 && processes[index].pid == pid) {
            return &processes[index];
        }
    }

    return 0;
}

static void signal_clear_locked(struct signal_process *process)
{
    memset(process, 0, sizeof(*process));
    if (stats.processes > 0) {
        stats.processes--;
    }
}

static int signal_destroy_locked(struct signal_process *process)
{
    if (!signal_entry_usable(process)) {
        return signal_fail(SIGNAL_ESRCH);
    }
    if (current_process == process) {
        current_process = 0;
    }
    if (process->dispatch_refs != 0) {
        /*
         * A handler is executing on another CPU.  Keep the slot pinned so
         * its saved frame cannot be reused underneath it; the final unpin
         * in signal_dispatch_handler() performs the real teardown.
         */
        process->terminated = 1;
        process->destroy_pending = 1;
        return signal_ok();
    }

    signal_clear_locked(process);

    return signal_ok();
}

static struct signal_process *signal_create_locked(int pid)
{
    struct signal_process *process = 0;

    if (signal_ready == 0 || !signal_pid_valid(pid) ||
        signal_lookup_locked(pid) != 0) {
        return 0;
    }

    for (uint32_t index = 0; index < SIGNAL_MAX_PROCESSES; ++index) {
        if (processes[index].used == 0) {
            process = &processes[index];
            break;
        }
    }

    if (process == 0) {
        for (uint32_t index = 0; index < SIGNAL_MAX_PROCESSES; ++index) {
            if (processes[index].used != 0 &&
                processes[index].terminated != 0 &&
                processes[index].dispatch_refs == 0) {
                (void)signal_destroy_locked(&processes[index]);
                process = &processes[index];
                break;
            }
        }
    }

    if (process == 0) {
        return 0;
    }

    memset(process, 0, sizeof(*process));
    process->used = 1;
    process->pid = pid;
    process->space = mmap_current_space_get();
    process->generation = ++next_generation;
    if (process->generation == 0) {
        process->generation = ++next_generation;
    }
    for (int sig = 0; sig < SIGNAL_NSIG; ++sig) {
        process->actions[sig].handler = SIG_DFL;
    }
    stats.processes++;

    return process;
}

struct signal_process *signal_process_lookup(int pid)
{
    struct signal_process *process;
    uint64_t flags;

    if (!signal_pid_valid(pid)) {
        return 0;
    }

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return process;
}

struct signal_process *signal_process_create(int pid)
{
    struct signal_process *process;
    uint64_t flags;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_create_locked(pid);
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return process;
}

int signal_process_destroy(struct signal_process *process)
{
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    result = signal_destroy_locked(process);
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return result;
}

int signal_process_destroy_pid(int pid)
{
    struct signal_process *process;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    result = signal_destroy_locked(process);
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return result;
}

int signal_process_configure(struct signal_process *process, int uid,
                             int parent_pid, int privileged)
{
    uint64_t flags;

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (!signal_entry_usable(process)) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_ESRCH);
    }

    process->uid = uid;
    process->parent_pid = parent_pid;
    process->privileged = privileged != 0;
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return signal_ok();
}

uint32_t signal_process_generation(struct signal_process *process)
{
    uint64_t flags;
    uint32_t generation = 0;

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (signal_entry_usable(process)) {
        generation = process->generation;
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return generation;
}

struct signal_process *signal_current(void)
{
    struct signal_process *process;
    uint64_t flags;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = current_process;
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return process;
}

int signal_set_current(struct signal_process *process)
{
    uint64_t flags;

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (process != 0 && !signal_entry_usable(process)) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_ESRCH);
    }

    current_process = process;
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return signal_ok();
}

int signal_set_current_pid(int pid)
{
    struct signal_process *process = 0;
    uint64_t flags;

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (signal_pid_valid(pid)) {
        process = signal_lookup_locked(pid);
        if (process == 0) {
            process = signal_create_locked(pid);
        }
    }
    current_process = process;
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    if (pid != 0 && process == 0) {
        return signal_fail(SIGNAL_ESRCH);
    }

    return signal_ok();
}

static int signal_sigaction_validate_locked(struct signal_process *process,
                                            int sig,
                                            const struct sigaction *action,
                                            int from_user)
{
    if (!signal_valid(sig)) {
        return signal_fail(SIGNAL_EINVAL);
    }
    if (!signal_entry_usable(process)) {
        return signal_fail(SIGNAL_ESRCH);
    }

    if (action != 0) {
        if (!signal_catchable(sig)) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if (action->handler == SIG_ERR) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if ((action->flags & ~SIGNAL_SA_SUPPORTED_MASK) != 0) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if (from_user != 0 &&
            !signal_handler_valid_for(process,
                                      (const void *)action->handler)) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if (from_user != 0 && action->restorer != 0 &&
            !signal_handler_valid_for(process,
                                      (const void *)action->restorer)) {
            return signal_fail(SIGNAL_EINVAL);
        }
    }

    return signal_ok();
}

static void signal_sigaction_apply_locked(struct signal_process *process,
                                          int sig,
                                          const struct sigaction *action)
{
    if (action == 0) {
        return;
    }

    process->actions[sig] = *action;
    process->actions[sig].mask &=
        (uint32_t)~(signal_bit(SIGKILL) | signal_bit(SIGSTOP));
}

static int signal_sigaction_locked(struct signal_process *process, int sig,
                                   const struct sigaction *action,
                                   struct sigaction *old_action, int from_user)
{
    int result = signal_sigaction_validate_locked(process, sig, action,
                                                  from_user);

    if (result != 0) {
        return result;
    }
    if (old_action != 0) {
        *old_action = process->actions[sig];
    }
    signal_sigaction_apply_locked(process, sig, action);

    return signal_ok();
}

int signal_sigaction(int pid, int sig, const struct sigaction *action,
                     struct sigaction *old_action)
{
    struct signal_process *process;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    result = signal_sigaction_locked(process, sig, action, old_action, 0);
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return result;
}

static int signal_procmask_compute_locked(struct signal_process *process,
                                          int how, uint64_t set,
                                          uint64_t *new_set)
{
    uint64_t reject = signal_bit(SIGKILL) | signal_bit(SIGSTOP);
    uint64_t value;

    if (how != SIG_BLOCK && how != SIG_UNBLOCK && how != SIG_SETMASK) {
        return signal_fail(SIGNAL_EINVAL);
    }
    if (!signal_entry_usable(process)) {
        return signal_fail(SIGNAL_ESRCH);
    }

    set &= ~reject;
    value = process->blocked;
    if (how == SIG_BLOCK) {
        value |= set;
    } else if (how == SIG_UNBLOCK) {
        value &= ~set;
    } else {
        value = set;
    }
    value &= ~reject;
    *new_set = value;

    return signal_ok();
}

static int signal_procmask_locked(struct signal_process *process, int how,
                                  uint64_t set, uint64_t *old_set)
{
    uint64_t new_set = 0;
    int result = signal_procmask_compute_locked(process, how, set, &new_set);

    if (result != 0) {
        return result;
    }
    if (old_set != 0) {
        *old_set = process->blocked;
    }
    process->blocked = new_set;

    return signal_ok();
}

int signal_procmask(int pid, int how, uint64_t set, uint64_t *old_set)
{
    struct signal_process *process;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    result = signal_procmask_locked(process, how, set, old_set);
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return result;
}

static int signal_authorize_locked(struct signal_process *caller,
                                   struct signal_process *target)
{
    if (!signal_entry_usable(target)) {
        return -SIGNAL_ESRCH;
    }
    if (caller == 0) {
        return 0;
    }
    if (caller == target || caller->privileged != 0) {
        return 0;
    }
    /*
     * POSIX permits a task to signal a peer that shares its real/effective uid.
     * A task may also signal its own children (job control/child reaping) or
     * hold the explicit privileged capability.  Dissimilar uids are rejected
     * with EPERM.
     */
    if (caller->uid == target->uid || target->parent_pid == caller->pid) {
        return 0;
    }

    return -SIGNAL_EPERM;
}

static int signal_kill_locked(struct signal_process *caller,
                              struct signal_process *target, int sig)
{
    int auth = signal_authorize_locked(caller, target);

    if (auth != 0) {
        return signal_fail(-auth);
    }
    if (target->terminated != 0) {
        return signal_fail(SIGNAL_ESRCH);
    }
    if (sig == 0) {
        return signal_ok();
    }
    if (!signal_valid(sig)) {
        return signal_fail(SIGNAL_EINVAL);
    }

    if ((target->pending & signal_bit(sig)) == 0) {
        target->pending |= signal_bit(sig);
        target->pending_count++;
    }
    target->raised++;
    target->last_signal = sig;
    stats.raised++;

    return signal_ok();
}

int signal_kill(int pid, int sig)
{
    struct signal_process *target;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    target = signal_lookup_locked(pid);
    result = signal_kill_locked(0, target, sig);
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    if (result == 0 && sig != 0) {
        (void)futex_interrupt_pid((uint32_t)pid);
    }
    return result;
}

int signal_raise(int sig)
{
    struct signal_process *caller;
    uint64_t flags;
    int result;
    int pid;

    flags = smp_spin_lock_irqsave(&signal_lock);
    caller = current_process;
    if (caller == 0 || caller->used == 0) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_ESRCH);
    }
    pid = caller->pid;
    result = signal_kill_locked(caller, caller, sig);
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    if (result == 0 && sig != 0) {
        (void)futex_interrupt_pid((uint32_t)pid);
    }
    return result;
}

int signal_pending_set(int pid, uint64_t *set)
{
    struct signal_process *process;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    if (process == 0 || process->used == 0) {
        result = signal_fail(SIGNAL_ESRCH);
    } else {
        if (set != 0) {
            *set = process->pending;
        }
        result = signal_ok();
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return result;
}

int signal_pending_blocked_set(int pid, uint64_t *set)
{
    struct signal_process *process;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    if (process == 0 || process->used == 0) {
        result = signal_fail(SIGNAL_ESRCH);
    } else {
        if (set != 0) {
            *set = process->pending & process->blocked;
        }
        result = signal_ok();
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return result;
}

int signal_process_set_uid(int pid, int uid)
{
    struct signal_process *process;
    uint64_t flags;
    int result;

    if (uid < 0) {
        return signal_fail(SIGNAL_EINVAL);
    }

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    if (process == 0 || process->used == 0) {
        result = signal_fail(SIGNAL_ESRCH);
    } else {
        process->uid = uid;
        result = signal_ok();
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return result;
}

int signal_current_uid(void)
{
    uint64_t flags;
    int uid = 0;

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (current_process != 0 && current_process->used != 0) {
        uid = current_process->uid;
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return uid;
}

enum signal_delivery signal_deliver(struct signal_process *process)
{
    uint64_t ready;
    uint64_t flags;
    int sig;
    struct sigaction *action;
    enum signal_delivery result;

    flags = smp_spin_lock_irqsave(&signal_lock);

    if (!signal_entry_usable(process) || process->terminated != 0) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return SIGNAL_DELIVERY_NONE;
    }
    if (process->in_handler != 0) {
        if ((process->active_flags & SA_NODEFER) == 0 ||
            process->frame_depth >= SIGNAL_HANDLER_DEPTH) {
            smp_spin_unlock_irqrestore(&signal_lock, flags);
            return SIGNAL_DELIVERY_NONE;
        }
    }

    ready = process->pending & ~process->blocked;
    if (process->stopped != 0) {
        if ((process->pending & signal_bit(SIGKILL)) != 0) {
            sig = SIGKILL;
        } else if ((process->pending & signal_bit(SIGCONT)) != 0) {
            sig = SIGCONT;
        } else {
            smp_spin_unlock_irqrestore(&signal_lock, flags);
            return SIGNAL_DELIVERY_NONE;
        }
    } else {
        sig = first_pending(ready);
    }
    if (sig == 0) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return SIGNAL_DELIVERY_NONE;
    }

    process->pending &= ~signal_bit(sig);
    if (process->pending_count > 0) {
        process->pending_count--;
    }
    process->last_signal = sig;

    if (sig == SIGCONT) {
        process->stopped = 0;
    }

    if (!signal_catchable(sig)) {
        if (sig == SIGKILL) {
            process->terminated = 1;
            result = SIGNAL_DELIVERY_TERMINATED;
            stats.terminated++;
            stats.killed++;
        } else {
            process->stopped = 1;
            result = SIGNAL_DELIVERY_STOPPED;
            stats.stopped++;
        }
        process->last_delivery = result;
        stats.delivered++;
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return result;
    }

    action = &process->actions[sig];

    if (action->handler == SIG_IGN) {
        process->ignored++;
        result = SIGNAL_DELIVERY_IGNORED;
        stats.ignored++;
    } else if (action->handler != SIG_DFL) {
        struct signal_saved_frame *frame;

        if (process->frame_depth >= SIGNAL_HANDLER_DEPTH) {
            process->pending |= signal_bit(sig);
            process->pending_count++;
            smp_spin_unlock_irqrestore(&signal_lock, flags);
            return SIGNAL_DELIVERY_NONE;
        }

        frame = &process->frames[process->frame_depth++];
        frame->context = process->context;
        frame->blocked = process->blocked;
        frame->signal = process->active_signal;
        frame->handler = process->active_handler;
        frame->flags = process->active_flags;
        frame->live_context = process->real_context;
        process->real_context = 0;

        process->siginfo.si_signo = sig;
        process->siginfo.si_errno = 0;
        process->siginfo.si_code = 0;
        process->siginfo.si_pad = 0;
        process->siginfo.si_addr = 0;
        process->ucontext.uc_flags = 0;
        process->ucontext.uc_context = frame->context;
        process->ucontext.uc_sigmask = frame->blocked;

        {
            uintptr_t stack_top =
                ((uintptr_t)process->handler_stack +
                 sizeof(process->handler_stack)) & ~(uintptr_t)0xF;

            stack_top -= sizeof(uint64_t);
            *(uint64_t *)stack_top =
                (uint64_t)(uintptr_t)signal_handler_restorer;
            process->context.rsp = stack_top;
        }

        process->context.rdi = (uint64_t)(uint32_t)sig;
        process->context.rsi = (uint64_t)(uintptr_t)&process->siginfo;
        process->context.rdx = (uint64_t)(uintptr_t)&process->ucontext;
        process->context.rip = (uint64_t)(uintptr_t)action->handler;
        if ((action->flags & SA_NODEFER) == 0) {
            process->blocked |= signal_bit(sig);
        }
        process->blocked |= (uint64_t)action->mask;
        process->blocked &= ~(signal_bit(SIGKILL) | signal_bit(SIGSTOP));
        process->active_signal = sig;
        process->active_handler = action->handler;
        process->active_flags = action->flags;
        process->in_handler = 1;
        process->handled++;
        stats.handler_calls++;
        result = SIGNAL_DELIVERY_HANDLED;
        if ((action->flags & SA_RESETHAND) != 0) {
            action->handler = SIG_DFL;
        }
    } else {
        result = default_delivery(sig);
        stats.default_actions++;
        if (result == SIGNAL_DELIVERY_IGNORED) {
            process->ignored++;
            stats.ignored++;
        } else if (result == SIGNAL_DELIVERY_CONTINUED) {
            process->default_actions++;
            stats.continued++;
        } else if (result == SIGNAL_DELIVERY_STOPPED) {
            process->stopped = 1;
            process->default_actions++;
            stats.stopped++;
        } else {
            process->terminated = 1;
            process->default_actions++;
            stats.terminated++;
            stats.killed++;
        }
    }

    process->last_delivery = result;
    stats.delivered++;
    smp_spin_unlock_irqrestore(&signal_lock, flags);
    return result;
}

int signal_dispatch_handler(struct signal_process *process)
{
    void (*handler)(int);
    int signo;
    int depth_before;
    int live_context;
    uint32_t generation;
    uint64_t flags;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (process == 0 || !signal_entry_usable(process) ||
        process->in_handler == 0) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_EINVAL);
    }

    handler = process->active_handler;
    signo = process->active_signal;
    depth_before = process->frame_depth;
    generation = process->generation;
    live_context = depth_before > 0 &&
                   process->frames[depth_before - 1].live_context != 0;
    if (handler == 0 || handler == SIG_DFL || handler == SIG_IGN) {
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return signal_fail(SIGNAL_EINVAL);
    }
    process->dispatch_refs++;

    if (live_context != 0 &&
        signal_handler_is_user((const void *)handler) != 0) {
        struct signal_context context = process->context;

        /*
         * Run the user handler on its real CPU context.  The return address
         * on the handler stack points at signal_handler_restorer, which
         * unwinds through sigreturn and restores the captured interrupt
         * context.  This call never returns.
         */
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        signal_context_restore(&context);
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    if ((process->active_flags & SA_SIGINFO) != 0) {
        void (*siginfo_handler)(int, struct signal_siginfo *, void *);

        siginfo_handler = (void (*)(int, struct signal_siginfo *, void *))
            (uintptr_t)handler;
        siginfo_handler(signo, &process->siginfo, &process->ucontext);
    } else {
        handler(signo);
    }

    flags = smp_spin_lock_irqsave(&signal_lock);
    if (signal_entry_usable(process) && process->generation == generation) {
        int live = 0;

        if (process->in_handler != 0 &&
            process->frame_depth == depth_before) {
            result = signal_sigreturn_locked(process, &live);
        } else {
            result = signal_ok();
        }
        if (process->dispatch_refs > 0) {
            process->dispatch_refs--;
        }
        if (process->dispatch_refs == 0 && process->destroy_pending != 0) {
            signal_clear_locked(process);
        }
    } else {
        /*
         * The slot was cleared or reused while the handler ran.  Never
         * touch the saved frame in that case; generation mismatch makes
         * the stale pointer harmless.
         */
        result = signal_fail(SIGNAL_ESRCH);
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    return result;
}

static int signal_sigreturn_locked(struct signal_process *process,
                                   int *live_out)
{
    struct signal_saved_frame *frame;
    int live_context = 0;

    if (process == 0 || process->used == 0 || process->in_handler == 0 ||
        process->frame_depth <= 0) {
        return signal_fail(SIGNAL_EINVAL);
    }

    process->frame_depth--;
    frame = &process->frames[process->frame_depth];
    live_context = frame->live_context;
    process->context = frame->context;
    process->blocked = frame->blocked;
    process->active_signal = frame->signal;
    process->active_handler = frame->handler;
    process->active_flags = frame->flags;
    process->in_handler = process->frame_depth > 0 ? 1 : 0;
    process->sigreturns++;
    stats.sigreturns++;
    if (live_out != 0) {
        *live_out = live_context;
    }

    return signal_ok();
}

void signal_handler_restorer_c(void)
{
    (void)signal_sigreturn(signal_current());

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

int signal_sigreturn(struct signal_process *process)
{
    struct signal_context context;
    uint64_t flags;
    int live = 0;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    result = signal_sigreturn_locked(process, &live);
    if (result == 0 && live != 0) {
        context = process->context;
        if (process->dispatch_refs > 0) {
            process->dispatch_refs--;
        }
        if (process->dispatch_refs == 0 && process->destroy_pending != 0) {
            signal_clear_locked(process);
        }
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    if (result != 0) {
        return result;
    }
    if (live != 0) {
        signal_context_restore(&context);
    }

    return result;
}

static uint64_t signal_alarm_remaining_locked(
    const struct signal_process *process)
{
    if (process->alarm_armed == 0) {
        return 0;
    }
    if (process->alarm_deadline <= signal_clock) {
        return 0;
    }

    return process->alarm_deadline - signal_clock;
}

static int64_t signal_alarm_result(uint64_t remaining)
{
    if (remaining > (uint64_t)INT64_MAX) {
        return INT64_MAX;
    }

    return (int64_t)remaining;
}

int64_t signal_alarm(int pid, uint64_t ticks)
{
    struct signal_process *process;
    uint64_t flags;
    uint64_t remaining = 0;
    int result;

    flags = smp_spin_lock_irqsave(&signal_lock);
    process = signal_lookup_locked(pid);
    if (process == 0 || process->used == 0) {
        result = signal_fail(SIGNAL_ESRCH);
    } else {
        remaining = signal_alarm_remaining_locked(process);
        if (ticks == 0) {
            /* POSIX alarm(0) cancels a previously armed alarm. */
            process->alarm_armed = 0;
            process->alarm_deadline = 0;
            result = signal_ok();
        } else {
            if (ticks > UINT64_MAX - signal_clock) {
                process->alarm_deadline = UINT64_MAX;
            } else {
                process->alarm_deadline = signal_clock + ticks;
            }
            process->alarm_armed = 1;
            result = signal_ok();
        }
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    if (result != 0) {
        return (int64_t)result;
    }
    return signal_alarm_result(remaining);
}

void signal_tick(void)
{
    uint32_t interrupted[SIGNAL_MAX_PROCESSES];
    uint32_t interrupted_count = 0;
    uint64_t flags;

    flags = smp_spin_lock_irqsave(&signal_lock);
    signal_clock++;
    for (uint32_t index = 0; index < SIGNAL_MAX_PROCESSES; ++index) {
        struct signal_process *process = &processes[index];

        if (process->used == 0 || process->alarm_armed == 0) {
            continue;
        }
        if (signal_clock < process->alarm_deadline) {
            continue;
        }
        process->alarm_armed = 0;
        process->alarm_deadline = 0;
        if (process->terminated != 0) {
            continue;
        }
        if ((process->pending & signal_bit(SIGALRM)) == 0) {
            process->pending |= signal_bit(SIGALRM);
            process->pending_count++;
        }
        process->raised++;
        process->last_signal = SIGALRM;
        stats.raised++;
        if (interrupted_count < SIGNAL_MAX_PROCESSES) {
            interrupted[interrupted_count++] = (uint32_t)process->pid;
        }
    }
    smp_spin_unlock_irqrestore(&signal_lock, flags);

    /*
     * SIGALRM must be able to break a blocking wait.  The target is not the
     * current task, so the normal tick delivery path cannot reach it; wake
     * any futex wait it is parked on, exactly as kill()/raise() do.
     */
    for (uint32_t index = 0; index < interrupted_count; ++index) {
        (void)futex_interrupt_pid(interrupted[index]);
    }
}

static int signal_self_target_locked(uint64_t raw_pid,
                                     struct signal_process **out)
{
    struct signal_process *caller = current_process;
    int pid;

    if (raw_pid == 0) {
        pid = 0;
    } else {
        pid = signal_arg_pid(raw_pid);
        if (pid == 0) {
            return -SIGNAL_EINVAL;
        }
    }

    if (caller == 0 || caller->used == 0) {
        return -SIGNAL_ESRCH;
    }
    if (pid != 0 && pid != caller->pid) {
        return -SIGNAL_EPERM;
    }

    *out = caller;
    return 0;
}

int64_t signal_syscall(int number, const uint64_t *args, int argc)
{
    int64_t result;

    if (args == 0) {
        return signal_fail(SIGNAL_EINVAL);
    }

    last_error = 0;

    switch (number) {
    case SYS_KILL: {
        struct signal_process *caller;
        struct signal_process *target;
        uint64_t flags;
        int pid;
        int sig;

        if (argc < 2) {
            return signal_fail(SIGNAL_EINVAL);
        }
        pid = signal_arg_pid(args[0]);
        if (pid == 0) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if (args[1] == 0) {
            sig = 0;
        } else {
            sig = signal_arg_signal(args[1]);
            if (sig == 0) {
                return signal_fail(SIGNAL_EINVAL);
            }
        }

        flags = smp_spin_lock_irqsave(&signal_lock);
        caller = current_process;
        target = signal_lookup_locked(pid);
        if (caller == 0 || caller->used == 0) {
            result = signal_fail(SIGNAL_ESRCH);
        } else {
            result = signal_kill_locked(caller, target, sig);
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (result == 0 && sig != 0) {
            (void)futex_interrupt_pid((uint32_t)pid);
        }
        return result;
    }
    case SYS_RAISE: {
        struct signal_process *caller;
        uint64_t flags;
        int sig;
        int pid;

        if (argc < 1) {
            return signal_fail(SIGNAL_EINVAL);
        }
        sig = signal_arg_signal(args[0]);
        if (sig == 0) {
            return signal_fail(SIGNAL_EINVAL);
        }

        flags = smp_spin_lock_irqsave(&signal_lock);
        caller = current_process;
        if (caller == 0 || caller->used == 0) {
            smp_spin_unlock_irqrestore(&signal_lock, flags);
            return signal_fail(SIGNAL_ESRCH);
        }
        pid = caller->pid;
        result = signal_kill_locked(caller, caller, sig);
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (result == 0) {
            (void)futex_interrupt_pid((uint32_t)pid);
        }
        return result;
    }
    case SYS_SIGACTION: {
        struct sigaction kernel_action;
        struct sigaction kernel_old;
        const struct sigaction *action_ptr = 0;
        struct signal_process *process;
        uint64_t flags;
        int sig;
        int rc;

        if (argc < 4) {
            return signal_fail(SIGNAL_EINVAL);
        }
        sig = signal_arg_signal(args[1]);
        if (sig == 0) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if (args[2] != 0) {
            if (copy_from_user(&kernel_action, (const void *)(uintptr_t)args[2],
                               sizeof(kernel_action)) != 0) {
                return signal_fail(SIGNAL_EFAULT);
            }
            action_ptr = &kernel_action;
        }

        /*
         * POSIX requires that a failed syscall leave the disposition
         * untouched.  Validate the new action and snapshot the old one
         * first, copy the old action out (which may fault), and only then
         * commit the new disposition.
         */
        flags = smp_spin_lock_irqsave(&signal_lock);
        rc = signal_self_target_locked(args[0], &process);
        if (rc == 0) {
            rc = signal_sigaction_validate_locked(process, sig, action_ptr, 1);
        }
        if (rc == 0 && args[3] != 0) {
            kernel_old = process->actions[sig];
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (rc != 0) {
            return rc;
        }
        if (args[3] != 0 &&
            copy_to_user((void *)(uintptr_t)args[3], &kernel_old,
                         sizeof(kernel_old)) != 0) {
            return signal_fail(SIGNAL_EFAULT);
        }
        if (action_ptr != 0) {
            flags = smp_spin_lock_irqsave(&signal_lock);
            rc = signal_self_target_locked(args[0], &process);
            if (rc == 0) {
                signal_sigaction_apply_locked(process, sig, action_ptr);
            }
            smp_spin_unlock_irqrestore(&signal_lock, flags);
            if (rc != 0) {
                return rc;
            }
        }
        return signal_ok();
    }
    case SYS_SIGPROCMASK: {
        struct signal_process *process;
        uint64_t new_set = 0;
        uint64_t kernel_old = 0;
        uint64_t flags;
        int rc;

        if (argc < 4) {
            return signal_fail(SIGNAL_EINVAL);
        }
        if (args[1] > (uint64_t)SIGNAL_PID_MAX) {
            return signal_fail(SIGNAL_EINVAL);
        }

        /*
         * Compute the prospective mask and snapshot the old one without
         * committing.  The commit happens only after any copy_to_user of
         * the old mask has succeeded, so EFAULT cannot mutate the mask.
         */
        flags = smp_spin_lock_irqsave(&signal_lock);
        rc = signal_self_target_locked(args[0], &process);
        if (rc == 0) {
            kernel_old = process->blocked;
            rc = signal_procmask_compute_locked(
                process, (int)args[1], args[2] & SIGNAL_VALID_MASK, &new_set);
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (rc != 0) {
            return rc;
        }
        if (args[3] != 0 &&
            copy_to_user((void *)(uintptr_t)args[3], &kernel_old,
                         sizeof(kernel_old)) != 0) {
            return signal_fail(SIGNAL_EFAULT);
        }

        flags = smp_spin_lock_irqsave(&signal_lock);
        rc = signal_self_target_locked(args[0], &process);
        if (rc == 0) {
            process->blocked = new_set;
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);
        return rc;
    }
    case SYS_SIGRETURN: {
        struct signal_process *process;
        struct signal_context context;
        uint64_t flags;
        int live = 0;
        int rc;

        if (argc < 1) {
            return signal_fail(SIGNAL_EINVAL);
        }

        flags = smp_spin_lock_irqsave(&signal_lock);
        rc = signal_self_target_locked(args[0], &process);
        if (rc == 0) {
            rc = signal_sigreturn_locked(process, &live);
        }
        if (rc == 0 && live != 0) {
            context = process->context;
            if (process->dispatch_refs > 0) {
                process->dispatch_refs--;
            }
            if (process->dispatch_refs == 0 &&
                process->destroy_pending != 0) {
                signal_clear_locked(process);
            }
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (rc != 0) {
            return rc;
        }
        if (live != 0) {
            signal_context_restore(&context);
        }
        return rc;
    }
    case SYS_SIGPENDING: {
        struct signal_process *process;
        uint64_t pending = 0;
        uint64_t flags;
        int rc;

        if (argc < 2) {
            return signal_fail(SIGNAL_EINVAL);
        }

        flags = smp_spin_lock_irqsave(&signal_lock);
        rc = signal_self_target_locked(args[0], &process);
        if (rc == 0) {
            /*
             * POSIX sigpending() reports only signals that are both pending
             * and blocked.  signal_pending_set() remains the internal
             * all-pending observer used by the scheduler lifecycle tests.
             */
            pending = process->pending & process->blocked;
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (rc != 0) {
            return rc;
        }
        if (args[1] == 0 ||
            copy_to_user((void *)(uintptr_t)args[1], &pending,
                         sizeof(pending)) != 0) {
            return signal_fail(SIGNAL_EFAULT);
        }
        return signal_ok();
    }
    case SYS_ALARM: {
        struct signal_process *process;
        uint64_t remaining = 0;
        uint64_t flags;
        int rc;

        if (argc < 2) {
            return signal_fail(SIGNAL_EINVAL);
        }

        flags = smp_spin_lock_irqsave(&signal_lock);
        rc = signal_self_target_locked(args[0], &process);
        if (rc == 0) {
            remaining = signal_alarm_remaining_locked(process);
            process->alarm_deadline = 0;
            process->alarm_armed = 0;
            if (args[1] != 0) {
                if (args[1] > UINT64_MAX - signal_clock) {
                    process->alarm_deadline = UINT64_MAX;
                } else {
                    process->alarm_deadline = signal_clock + args[1];
                }
                process->alarm_armed = 1;
            }
            rc = signal_ok();
        }
        smp_spin_unlock_irqrestore(&signal_lock, flags);

        if (rc != 0) {
            return rc;
        }
        /* POSIX alarm() returns the number of ticks left on the old alarm. */
        return signal_alarm_result(remaining);
    }
    default:
        return signal_fail(SIGNAL_EINVAL);
    }
}

const struct signal_stats *signal_get_stats(void)
{
    return &stats;
}

int signal_last_error(void)
{
    return last_error;
}
