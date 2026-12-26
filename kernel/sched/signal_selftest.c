#include "signal_selftest.h"

#include "memutil.h"
#include "mmap.h"
#include "serial.h"
#include "signal.h"
#include "uaccess.h"

static volatile int handler_calls;
static volatile int handler_last_sig;
static volatile int handler_saw_mask;
static volatile int handler_did_sigreturn;

static volatile int siginfo_calls;
static volatile int siginfo_signo_ok;
static volatile int siginfo_args_ok;
static volatile int real_context_resumed;

static struct mmap_space *signal_space;
static struct mmap_space *signal_other_space;
static uint8_t *signal_user;
static uint8_t *signal_user_exec;
static uint8_t *signal_other_exec;
static void (*signal_user_handler)(int);
static struct signal_process *dispatch_destroy_target;
static volatile int dispatch_destroy_calls;

static uint64_t sbit(int sig)
{
    return 1ULL << (uint32_t)sig;
}

static int signal_test_fail(const char *stage)
{
    serial_puts("RBOS_L3_SIGNAL_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static int signal_user_setup(void)
{
    signal_space = mmap_space_create();
    if (signal_space == 0) {
        return signal_test_fail("user_space");
    }
    if (mmap_set_current_space(signal_space) != 0) {
        return signal_test_fail("user_bind");
    }
    signal_user = (uint8_t *)mmap_anon(
        signal_space, MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (signal_user == 0) {
        return signal_test_fail("user_map");
    }

    signal_user_exec = (uint8_t *)mmap_anon(
        signal_space, MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (signal_user_exec == 0) {
        return signal_test_fail("user_exec_map");
    }
    {
        /*
         * incq (%rax); ret with rax = &signal_user[0].  Executing this as a
         * real user handler proves the handler path enters user code and
         * returns through the restorer rather than calling a kernel stub.
         */
        uint8_t code[14];
        uint64_t counter = (uint64_t)(uintptr_t)signal_user;

        code[0] = 0x48;
        code[1] = 0xB8;
        for (uint32_t index = 0; index < 8; ++index) {
            code[2 + index] = (uint8_t)(counter >> (8 * index));
        }
        code[10] = 0x48;
        code[11] = 0xFF;
        code[12] = 0x00;
        code[13] = 0xC3;

        if (copy_to_user(signal_user_exec, code, sizeof(code)) != 0) {
            return signal_test_fail("user_exec_write");
        }
    }
    if (mmap_mprotect(signal_space, signal_user_exec, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_EXEC) != 0) {
        return signal_test_fail("user_exec_prot");
    }
    signal_user_handler = (void (*)(int))signal_user_exec;

    return 0;
}

static int signal_stage_action(void *user, void (*handler)(int), uint32_t flags,
                               uint32_t mask)
{
    struct sigaction action;

    memset(&action, 0, sizeof(action));
    action.handler = handler;
    action.flags = flags;
    action.mask = mask;
    return copy_to_user(user, &action, sizeof(action));
}

static void selftest_handler(int sig)
{
    struct signal_process *process = signal_current();

    handler_calls++;
    handler_last_sig = sig;
    if (process != 0 && (process->blocked & sbit(sig)) != 0) {
        handler_saw_mask = 1;
    }
    if (signal_sigreturn(process) == 0) {
        handler_did_sigreturn++;
    }
}

static void selftest_siginfo_handler(int sig, struct signal_siginfo *info,
                                     void *ucontext)
{
    struct signal_process *process = signal_current();

    siginfo_calls++;
    if (sig == info->si_signo) {
        siginfo_signo_ok = 1;
    }
    if (info != 0 && ucontext != 0 && info->si_errno == 0) {
        siginfo_args_ok = 1;
    }
    (void)signal_sigreturn(process);
}

static int signal_test_mask(struct signal_process **out)
{
    struct signal_process *process = signal_process_create(101);
    struct sigaction action;
    struct sigaction old_action;
    uint64_t old_mask = 0;
    uint64_t pending = 0;
    enum signal_delivery delivery;

    if (process == 0) {
        return signal_test_fail("mask_create");
    }
    if (signal_set_current(process) != 0) {
        return signal_test_fail("mask_current");
    }

    memset(&action, 0, sizeof(action));
    action.handler = selftest_handler;
    action.flags = 0;
    action.mask = 0;

    if (signal_sigaction(101, SIGUSR1, &action, &old_action) != 0) {
        return signal_test_fail("mask_action");
    }
    if (old_action.handler != SIG_DFL) {
        return signal_test_fail("mask_old_action");
    }

    if (signal_procmask(101, SIG_BLOCK, sbit(SIGUSR1), &old_mask) != 0) {
        return signal_test_fail("mask_block");
    }
    if (old_mask != 0) {
        return signal_test_fail("mask_old_mask");
    }
    if ((process->blocked & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("mask_not_blocked");
    }

    if (signal_raise(SIGUSR1) != 0) {
        return signal_test_fail("mask_raise");
    }
    if ((process->pending & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("mask_not_pending");
    }
    if (signal_pending_set(101, &pending) != 0 ||
        (pending & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("mask_pending_set");
    }

    delivery = signal_deliver(process);
    if (delivery != SIGNAL_DELIVERY_NONE) {
        return signal_test_fail("mask_delivered_while_blocked");
    }
    if ((process->pending & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("mask_pending_cleared");
    }

    serial_puts("RBOS_L3_SIGNAL_MASK_OK PENDING=");
    serial_write_hex(pending);
    serial_puts("\n");

    *out = process;
    return 0;
}

static int signal_test_handler_sigreturn(struct signal_process *process)
{
    struct sigaction action;
    uint64_t old_mask = 0;
    enum signal_delivery delivery;

    if (signal_procmask(101, SIG_UNBLOCK, sbit(SIGUSR1), &old_mask) != 0) {
        return signal_test_fail("unblock");
    }
    if ((process->blocked & sbit(SIGUSR1)) != 0) {
        return signal_test_fail("unblock_still_blocked");
    }
    serial_puts("RBOS_L3_SIGNAL_UNBLOCK_OK OLD=");
    serial_write_hex(old_mask);
    serial_puts("\n");

    process->context.rip = 0x1000;
    process->context.rsp = 0x2000;
    process->context.rflags = 0x202;
    process->context.rax = 0xAA;
    process->context.rbx = 0xBB;
    process->context.rcx = 0xCC;
    process->context.rdx = 0xDD;
    process->context.rsi = 0xEE;
    process->context.rdi = 0x55;
    process->context.rbp = 0x66;
    process->context.r8 = 0x88;
    process->context.r9 = 0x99;
    process->context.r10 = 0x1010;
    process->context.r11 = 0x1111;
    process->context.r12 = 0x1212;
    process->context.r13 = 0x1313;
    process->context.r14 = 0x1414;
    process->context.r15 = 0x1515;

    handler_calls = 0;
    handler_last_sig = 0;
    handler_saw_mask = 0;
    handler_did_sigreturn = 0;

    delivery = signal_deliver(process);
    if (delivery != SIGNAL_DELIVERY_HANDLED) {
        return signal_test_fail("deliver_handler");
    }
    if (process->in_handler != 1) {
        return signal_test_fail("handler_not_active");
    }
    if (process->context.rip != (uint64_t)(uintptr_t)selftest_handler) {
        return signal_test_fail("handler_rip");
    }
    if (process->context.rdi != (uint64_t)SIGUSR1) {
        return signal_test_fail("handler_signo");
    }
    if ((process->pending & sbit(SIGUSR1)) != 0) {
        return signal_test_fail("handler_pending");
    }
    if ((process->blocked & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("handler_automask");
    }

    if (signal_dispatch_handler(process) != 0) {
        return signal_test_fail("dispatch_handler");
    }
    if (handler_calls != 1) {
        return signal_test_fail("handler_calls");
    }
    if (handler_last_sig != SIGUSR1) {
        return signal_test_fail("handler_signal");
    }
    if (handler_saw_mask != 1) {
        return signal_test_fail("handler_mask");
    }
    if (handler_did_sigreturn != 1) {
        return signal_test_fail("handler_sigreturn");
    }
    if (process->in_handler != 0) {
        return signal_test_fail("handler_still_active");
    }
    if (process->context.rip != 0x1000 || process->context.rsp != 0x2000 ||
        process->context.rflags != 0x202 ||
        process->context.rax != 0xAA || process->context.rbx != 0xBB ||
        process->context.rcx != 0xCC || process->context.rdx != 0xDD ||
        process->context.rsi != 0xEE || process->context.rdi != 0x55 ||
        process->context.rbp != 0x66 || process->context.r8 != 0x88 ||
        process->context.r9 != 0x99 || process->context.r10 != 0x1010 ||
        process->context.r11 != 0x1111 || process->context.r12 != 0x1212 ||
        process->context.r13 != 0x1313 || process->context.r14 != 0x1414 ||
        process->context.r15 != 0x1515) {
        return signal_test_fail("sigreturn_context");
    }
    if (process->blocked != 0) {
        return signal_test_fail("sigreturn_mask");
    }
    if (process->sigreturns == 0) {
        return signal_test_fail("sigreturn_counter");
    }

    serial_puts("RBOS_L3_SIGNAL_HANDLER_OK SIG=");
    serial_write_hex((uint64_t)handler_last_sig);
    serial_puts(" CALLS=");
    serial_write_hex((uint64_t)handler_calls);
    serial_puts("\n");
    serial_puts("RBOS_L3_SIGNAL_SIGRETURN_OK RIP=");
    serial_write_hex(process->context.rip);
    serial_puts(" RSP=");
    serial_write_hex(process->context.rsp);
    serial_puts("\n");

    memset(&action, 0, sizeof(action));
    action.handler = selftest_handler;
    action.flags = SA_NODEFER;
    if (signal_sigaction(101, SIGUSR1, &action, 0) != 0 ||
        signal_raise(SIGUSR1) != 0) {
        return signal_test_fail("nodefer_setup");
    }
    handler_calls = 0;
    handler_last_sig = 0;
    handler_saw_mask = 0;
    handler_did_sigreturn = 0;
    if (signal_deliver(process) != SIGNAL_DELIVERY_HANDLED) {
        return signal_test_fail("nodefer_deliver");
    }
    if ((process->blocked & sbit(SIGUSR1)) != 0) {
        return signal_test_fail("nodefer_blocked");
    }
    if (signal_dispatch_handler(process) != 0) {
        return signal_test_fail("nodefer_dispatch");
    }
    if (handler_calls != 1 || handler_did_sigreturn != 1) {
        return signal_test_fail("nodefer_handler");
    }
    serial_puts("RBOS_L3_SIGNAL_NODEFER_OK SIG=");
    serial_write_hex((uint64_t)SIGUSR1);
    serial_puts("\n");

    return 0;
}

static int signal_test_ignore_reset(struct signal_process *process)
{
    struct sigaction action;
    struct sigaction current;
    enum signal_delivery delivery;

    memset(&action, 0, sizeof(action));
    action.handler = SIG_IGN;
    if (signal_sigaction(101, SIGUSR2, &action, 0) != 0) {
        return signal_test_fail("ignore_action");
    }
    if (signal_raise(SIGUSR2) != 0) {
        return signal_test_fail("ignore_raise");
    }
    delivery = signal_deliver(process);
    if (delivery != SIGNAL_DELIVERY_IGNORED) {
        return signal_test_fail("ignore_delivery");
    }

    memset(&action, 0, sizeof(action));
    action.handler = selftest_handler;
    action.flags = SA_RESETHAND;
    if (signal_sigaction(101, SIGUSR1, &action, 0) != 0) {
        return signal_test_fail("reset_action");
    }
    if (signal_raise(SIGUSR1) != 0) {
        return signal_test_fail("reset_raise");
    }
    handler_calls = 0;
    handler_did_sigreturn = 0;
    delivery = signal_deliver(process);
    if (delivery != SIGNAL_DELIVERY_HANDLED) {
        return signal_test_fail("reset_delivery");
    }
    if (signal_dispatch_handler(process) != 0) {
        return signal_test_fail("reset_dispatch");
    }
    if (handler_calls != 1 || handler_did_sigreturn != 1) {
        return signal_test_fail("reset_handler");
    }
    if (signal_sigaction(101, SIGUSR1, 0, &current) != 0) {
        return signal_test_fail("reset_query");
    }
    if (current.handler != SIG_DFL) {
        return signal_test_fail("reset_not_default");
    }

    return 0;
}

static int signal_test_defaults(void)
{
    struct signal_process *victim = signal_process_create(102);
    struct signal_process *kill_victim = signal_process_create(103);
    struct sigaction action;
    uint64_t old_mask = 0;
    enum signal_delivery delivery;

    if (victim == 0 || kill_victim == 0) {
        return signal_test_fail("default_create");
    }

    memset(&action, 0, sizeof(action));
    action.handler = selftest_handler;
    if (signal_sigaction(102, SIGKILL, &action, 0) == 0) {
        return signal_test_fail("kill_catchable");
    }
    if (signal_procmask(102, SIG_BLOCK, sbit(SIGKILL), &old_mask) != 0) {
        return signal_test_fail("kill_block_call");
    }
    if ((victim->blocked & sbit(SIGKILL)) != 0) {
        return signal_test_fail("kill_blocked");
    }

    if (signal_kill(102, SIGTERM) != 0) {
        return signal_test_fail("default_kill");
    }
    delivery = signal_deliver(victim);
    if (delivery != SIGNAL_DELIVERY_TERMINATED || victim->terminated == 0) {
        return signal_test_fail("default_terminate");
    }

    if (signal_kill(103, SIGKILL) != 0) {
        return signal_test_fail("kill_signal");
    }
    delivery = signal_deliver(kill_victim);
    if (delivery != SIGNAL_DELIVERY_TERMINATED ||
        kill_victim->terminated == 0) {
        return signal_test_fail("kill_terminate");
    }

    serial_puts("RBOS_L3_SIGNAL_DEFAULT_OK TERM=1 KILL=1\n");
    return 0;
}

static int signal_test_syscalls(struct signal_process *controller)
{
    struct signal_process *target = signal_process_create(104);
    struct signal_process *foreign = signal_process_create(107);
    struct signal_process *child = signal_process_create(108);
    struct sigaction observed;
    struct sigaction sentinel;
    uint8_t *u_action = signal_user;
    uint8_t *u_old = signal_user + 64;
    uint8_t *u_mask_old = signal_user + 128;
    uint8_t *u_pending = signal_user + 192;
    uint64_t args[4];
    uint64_t pending = 0;

    if (target == 0 || foreign == 0 || child == 0) {
        return signal_test_fail("syscall_create");
    }
    if (signal_process_configure(target, 0, 0, 0) != 0 ||
        signal_process_configure(foreign, 1, 0, 0) != 0 ||
        signal_process_configure(child, 1, 101, 0) != 0 ||
        signal_process_configure(controller, 0, 0, 0) != 0) {
        return signal_test_fail("syscall_configure");
    }

    if (signal_stage_action(u_action, signal_user_handler, 0, 0) != 0) {
        return signal_test_fail("syscall_stage");
    }

    if (signal_set_current(controller) != 0) {
        return signal_test_fail("syscall_controller");
    }

    args[0] = (uint64_t)104;
    args[1] = (uint64_t)SIGUSR1;
    if (signal_syscall(SYS_KILL, args, 2) != 0) {
        return signal_test_fail("syscall_kill");
    }
    if ((target->pending & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("syscall_kill_pending");
    }

    args[0] = (uint64_t)SIGUSR2;
    if (signal_syscall(SYS_RAISE, args, 1) != 0) {
        return signal_test_fail("syscall_raise");
    }
    if ((controller->pending & sbit(SIGUSR2)) == 0) {
        return signal_test_fail("syscall_raise_pending");
    }

    args[0] = (uint64_t)101;
    args[1] = (uint64_t)(uintptr_t)u_pending;
    if (signal_syscall(SYS_SIGPENDING, args, 2) != 0 ||
        copy_from_user(&pending, u_pending, sizeof(pending)) != 0) {
        return signal_test_fail("syscall_pending");
    }
    if ((pending & sbit(SIGUSR2)) != 0) {
        return signal_test_fail("syscall_pending_unblocked");
    }
    if (signal_procmask(101, SIG_BLOCK, sbit(SIGUSR2), 0) != 0) {
        return signal_test_fail("syscall_pending_block");
    }
    if (signal_syscall(SYS_SIGPENDING, args, 2) != 0 ||
        copy_from_user(&pending, u_pending, sizeof(pending)) != 0) {
        return signal_test_fail("syscall_pending_blocked");
    }
    if ((pending & sbit(SIGUSR2)) == 0) {
        return signal_test_fail("syscall_pending_bits");
    }
    if (signal_procmask(101, SIG_UNBLOCK, sbit(SIGUSR2), 0) != 0) {
        return signal_test_fail("syscall_pending_unblock");
    }

    args[0] = (uint64_t)101;
    args[1] = (uint64_t)SIGUSR1;
    args[2] = (uint64_t)(uintptr_t)u_action;
    args[3] = (uint64_t)(uintptr_t)u_old;
    if (signal_syscall(SYS_SIGACTION, args, 4) != 0 ||
        copy_from_user(&observed, u_old, sizeof(observed)) != 0) {
        return signal_test_fail("syscall_sigaction");
    }
    if (observed.handler != SIG_DFL) {
        return signal_test_fail("syscall_sigaction_old");
    }

    memset(&sentinel, 0, sizeof(sentinel));
    sentinel.handler = SIG_IGN;
    if (copy_to_user(u_old, &sentinel, sizeof(sentinel)) != 0 ||
        signal_stage_action(u_action, selftest_handler, 0, 0) != 0) {
        return signal_test_fail("syscall_kernel_handler_stage");
    }
    args[0] = (uint64_t)101;
    args[1] = (uint64_t)SIGUSR1;
    args[2] = (uint64_t)(uintptr_t)u_action;
    args[3] = (uint64_t)(uintptr_t)u_old;
    if (signal_syscall(SYS_SIGACTION, args, 4) != -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("syscall_kernel_handler");
    }
    if (copy_from_user(&observed, u_old, sizeof(observed)) != 0 ||
        observed.handler != SIG_IGN) {
        return signal_test_fail("syscall_sigaction_failure_mutated_old");
    }

    if (signal_stage_action(u_action, (void (*)(int))signal_user, 0, 0) != 0) {
        return signal_test_fail("syscall_nonexec_handler_stage");
    }
    if (signal_syscall(SYS_SIGACTION, args, 4) != -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("syscall_nonexec_handler");
    }
    if (signal_stage_action(u_action, signal_user_handler, 0, 0) != 0) {
        return signal_test_fail("syscall_restage");
    }

    args[0] = (uint64_t)101;
    args[1] = (uint64_t)SIG_BLOCK;
    args[2] = sbit(SIGUSR1);
    args[3] = (uint64_t)(uintptr_t)u_mask_old;
    if (signal_syscall(SYS_SIGPROCMASK, args, 4) != 0 ||
        copy_from_user(&pending, u_mask_old, sizeof(pending)) != 0) {
        return signal_test_fail("syscall_procmask");
    }
    if (pending != 0 || (controller->blocked & sbit(SIGUSR1)) == 0) {
        return signal_test_fail("syscall_procmask_state");
    }

    args[0] = (uint64_t)101;
    args[1] = (uint64_t)SIG_UNBLOCK;
    args[2] = sbit(SIGUSR1);
    args[3] = (uint64_t)(uintptr_t)u_mask_old;
    if (signal_syscall(SYS_SIGPROCMASK, args, 4) != 0) {
        return signal_test_fail("syscall_unblock");
    }
    {
        uint64_t counter_before = 0;
        uint64_t counter_after = 0;
        uint64_t zero = 0;

        if (copy_to_user(signal_user, &zero, sizeof(zero)) != 0 ||
            copy_from_user(&counter_before, signal_user,
                           sizeof(counter_before)) != 0) {
            return signal_test_fail("syscall_user_handler_setup");
        }
        args[0] = (uint64_t)SIGUSR1;
        if (signal_syscall(SYS_RAISE, args, 1) != 0) {
            return signal_test_fail("syscall_user_handler_raise");
        }
        if (signal_deliver(controller) != SIGNAL_DELIVERY_HANDLED) {
            return signal_test_fail("syscall_user_handler_deliver");
        }
        /*
         * Execute the installed user handler end-to-end instead of only
         * issuing sigreturn by hand.
         */
        if (signal_dispatch_handler(controller) != 0) {
            return signal_test_fail("syscall_user_handler_dispatch");
        }
        if (copy_from_user(&counter_after, signal_user,
                           sizeof(counter_after)) != 0 ||
            counter_after != counter_before + 1) {
            return signal_test_fail("syscall_user_handler_executed");
        }
        if (controller->in_handler != 0) {
            return signal_test_fail("syscall_user_handler_state");
        }
    }

    args[0] = (uint64_t)SIGUSR1;
    if (signal_syscall(SYS_RAISE, args, 1) != 0) {
        return signal_test_fail("syscall_sigreturn_raise");
    }
    if (signal_deliver(controller) != SIGNAL_DELIVERY_HANDLED) {
        return signal_test_fail("syscall_sigreturn_deliver");
    }
    args[0] = 0;
    if (signal_syscall(SYS_SIGRETURN, args, 1) != 0) {
        return signal_test_fail("syscall_sigreturn");
    }
    if (controller->in_handler != 0) {
        return signal_test_fail("syscall_sigreturn_state");
    }

    serial_puts("RBOS_L3_SIGNAL_KILL_OK TARGET=104 SIG=");
    serial_write_hex((uint64_t)SIGUSR1);
    serial_puts("\n");
    serial_puts("RBOS_L3_SIGNAL_RAISE_OK SIG=");
    serial_write_hex((uint64_t)SIGUSR2);
    serial_puts("\n");
    serial_puts("RBOS_L3_SIGNAL_SYSCALL_OK KILL=1 RAISE=1 ACTION=1 MASK=1 "
                "PENDING=1 SIGRETURN=1\n");

    if (signal_syscall(SYS_KILL, 0, 2) != -(int64_t)SIGNAL_EINVAL ||
        signal_syscall(SYS_RAISE, 0, 1) != -(int64_t)SIGNAL_EINVAL ||
        signal_syscall(SYS_SIGACTION, 0, 4) != -(int64_t)SIGNAL_EINVAL ||
        signal_syscall(SYS_SIGPROCMASK, 0, 4) != -(int64_t)SIGNAL_EINVAL ||
        signal_syscall(SYS_SIGRETURN, 0, 1) != -(int64_t)SIGNAL_EINVAL ||
        signal_syscall(SYS_SIGPENDING, 0, 2) != -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("syscall_null_args");
    }

    args[0] = 0x100000065ULL;
    args[1] = (uint64_t)SIGUSR1;
    if (signal_syscall(SYS_KILL, args, 2) != -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("syscall_pid_overflow");
    }
    args[0] = (uint64_t)104;
    args[1] = 0x100000009ULL;
    if (signal_syscall(SYS_KILL, args, 2) != -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("syscall_sig_overflow");
    }
    args[0] = (uint64_t)999;
    args[1] = (uint64_t)SIGUSR1;
    if (signal_syscall(SYS_KILL, args, 2) != -(int64_t)SIGNAL_ESRCH) {
        return signal_test_fail("syscall_esrch");
    }
    args[0] = (uint64_t)104;
    args[1] = 0;
    if (signal_syscall(SYS_KILL, args, 2) != 0) {
        return signal_test_fail("syscall_probe");
    }
    args[0] = (uint64_t)104;
    args[1] = 999;
    if (signal_syscall(SYS_KILL, args, 2) != -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("syscall_einval");
    }

    args[0] = (uint64_t)104;
    args[1] = (uint64_t)SIGUSR1;
    args[2] = 0;
    args[3] = 0;
    if (signal_syscall(SYS_SIGACTION, args, 4) != -(int64_t)SIGNAL_EPERM ||
        signal_syscall(SYS_SIGPROCMASK, args, 4) != -(int64_t)SIGNAL_EPERM ||
        signal_syscall(SYS_SIGPENDING, args, 2) != -(int64_t)SIGNAL_EPERM ||
        signal_syscall(SYS_SIGRETURN, args, 1) != -(int64_t)SIGNAL_EPERM) {
        return signal_test_fail("syscall_self_only");
    }

    args[0] = (uint64_t)107;
    args[1] = (uint64_t)SIGUSR1;
    if (signal_syscall(SYS_KILL, args, 2) != -(int64_t)SIGNAL_EPERM) {
        return signal_test_fail("syscall_eperm");
    }
    args[0] = (uint64_t)108;
    if (signal_syscall(SYS_KILL, args, 2) != 0) {
        return signal_test_fail("syscall_parent");
    }
    if (signal_process_configure(controller, 0, 0, 1) != 0) {
        return signal_test_fail("syscall_privileged_setup");
    }
    args[0] = (uint64_t)107;
    if (signal_syscall(SYS_KILL, args, 2) != 0) {
        return signal_test_fail("syscall_privileged");
    }
    if (signal_process_configure(controller, 0, 0, 0) != 0) {
        return signal_test_fail("syscall_privileged_restore");
    }
    if (signal_last_error() != 0) {
        return signal_test_fail("syscall_last_error_clear");
    }

    {
        struct sigaction ignore;
        struct sigaction observed_action;
        uint64_t blocked_before;
        uint64_t bad_old = 0x1ULL;

        memset(&ignore, 0, sizeof(ignore));
        ignore.handler = SIG_IGN;
        if (signal_sigaction(101, SIGUSR2, &ignore, 0) != 0 ||
            signal_stage_action(u_action, signal_user_handler, 0, 0) != 0) {
            return signal_test_fail("syscall_atomic_setup");
        }

        args[0] = (uint64_t)101;
        args[1] = (uint64_t)SIGUSR2;
        args[2] = (uint64_t)(uintptr_t)u_action;
        args[3] = bad_old;
        if (signal_syscall(SYS_SIGACTION, args, 4) !=
            -(int64_t)SIGNAL_EFAULT) {
            return signal_test_fail("syscall_atomic_action_efault");
        }
        if (signal_sigaction(101, SIGUSR2, 0, &observed_action) != 0 ||
            observed_action.handler != SIG_IGN) {
            return signal_test_fail("syscall_atomic_action_mutated");
        }

        if (signal_procmask(101, SIG_SETMASK, 0, 0) != 0) {
            return signal_test_fail("syscall_atomic_mask_setup");
        }
        blocked_before = controller->blocked;
        args[0] = (uint64_t)101;
        args[1] = (uint64_t)SIG_BLOCK;
        args[2] = sbit(SIGUSR2);
        args[3] = bad_old;
        if (signal_syscall(SYS_SIGPROCMASK, args, 4) !=
            -(int64_t)SIGNAL_EFAULT) {
            return signal_test_fail("syscall_atomic_mask_efault");
        }
        if (controller->blocked != blocked_before) {
            return signal_test_fail("syscall_atomic_mask_mutated");
        }
    }

    args[0] = (uint64_t)101;
    args[1] = (uint64_t)SIGUSR2;
    args[2] = 0x1ULL;
    args[3] = 0;
    if (signal_syscall(SYS_SIGACTION, args, 4) != -(int64_t)SIGNAL_EFAULT) {
        return signal_test_fail("syscall_bad_action");
    }
    args[0] = (uint64_t)101;
    args[1] = 0x1ULL;
    if (signal_syscall(SYS_SIGPENDING, args, 2) != -(int64_t)SIGNAL_EFAULT) {
        return signal_test_fail("syscall_bad_pending");
    }
    if (signal_last_error() == 0) {
        return signal_test_fail("syscall_last_error_set");
    }

    serial_puts("RBOS_L3_SIGNAL_AUTH_OK SELF=1 EPERM=1 PARENT=1 "
                "PRIVILEGED=1\n");
    serial_puts("RBOS_L3_SIGNAL_LIMITS_OK NULL=1 OVERFLOW=1 EFAULT=1\n");
    serial_puts("RBOS_L3_SIGNAL_EFAULT_ATOMIC_OK ACTION=1 MASK=1\n");
    serial_puts("RBOS_L3_SIGNAL_HANDLER_VALIDATION_OK USER_EXEC=1 "
                "KERNEL_REJECT=1 NONEXEC_REJECT=1 IMMUTABLE_OLD=1\n");
    serial_puts("RBOS_L3_SIGNAL_LASTERROR_OK\n");

    (void)signal_process_destroy(target);
    (void)signal_process_destroy(foreign);
    (void)signal_process_destroy(child);

    if (signal_set_current(controller) != 0) {
        return signal_test_fail("syscall_restore");
    }

    return 0;
}

static int signal_test_job_control(void)
{
    struct signal_process *job = signal_process_create(105);
    enum signal_delivery delivery;

    if (job == 0) {
        return signal_test_fail("job_create");
    }

    if (signal_kill(105, SIGSTOP) != 0) {
        return signal_test_fail("job_stop_kill");
    }
    delivery = signal_deliver(job);
    if (delivery != SIGNAL_DELIVERY_STOPPED || job->stopped == 0) {
        return signal_test_fail("job_stop");
    }

    if (signal_kill(105, SIGCONT) != 0) {
        return signal_test_fail("job_cont_kill");
    }
    delivery = signal_deliver(job);
    if (delivery != SIGNAL_DELIVERY_CONTINUED || job->stopped != 0) {
        return signal_test_fail("job_cont");
    }

    if (signal_kill(105, SIGSTOP) != 0 ||
        signal_deliver(job) != SIGNAL_DELIVERY_STOPPED) {
        return signal_test_fail("job_stop2");
    }
    if (signal_procmask(105, SIG_BLOCK, sbit(SIGCONT), 0) != 0) {
        return signal_test_fail("job_cont_block");
    }
    if (signal_kill(105, SIGCONT) != 0) {
        return signal_test_fail("job_cont_blocked_kill");
    }
    delivery = signal_deliver(job);
    if (delivery != SIGNAL_DELIVERY_CONTINUED || job->stopped != 0) {
        return signal_test_fail("job_cont_blocked");
    }

    serial_puts("RBOS_L3_SIGNAL_JOB_OK STOP=1 CONT=1 BLOCKED_CONT=1\n");
    return 0;
}

static int signal_test_alarm(void)
{
    struct signal_process *process = signal_process_create(109);
    const struct signal_stats *stats = signal_get_stats();
    uint64_t killed_before;
    uint64_t args[2];
    int64_t previous;

    if (process == 0) {
        return signal_test_fail("alarm_create");
    }
    if (signal_set_current(process) != 0) {
        return signal_test_fail("alarm_current");
    }
    if (signal_alarm(109, 0) != 0 || process->alarm_armed != 0) {
        return signal_test_fail("alarm_cancel_zero");
    }
    if (signal_alarm(109, UINT64_MAX) != 0 ||
        process->alarm_armed == 0 || process->alarm_deadline != UINT64_MAX) {
        return signal_test_fail("alarm_overflow");
    }
    previous = signal_alarm(109, 0);
    if (previous <= 0 || process->alarm_armed != 0) {
        return signal_test_fail("alarm_cancel_overflow");
    }

    killed_before = stats->killed;
    if (signal_alarm(109, 2) != 0) {
        return signal_test_fail("alarm_set");
    }
    signal_tick();
    if ((process->pending & sbit(SIGALRM)) != 0) {
        return signal_test_fail("alarm_early");
    }
    signal_tick();
    if ((process->pending & sbit(SIGALRM)) == 0) {
        return signal_test_fail("alarm_missing");
    }
    if (stats->killed != killed_before) {
        return signal_test_fail("alarm_kill_stats");
    }

    /*
     * Exercise the SYS_ALARM surface, including POSIX's "return the old
     * remaining time" contract and the overflow/cancel paths.
     */
    if (signal_alarm(109, 0) != 0) {
        return signal_test_fail("alarm_syscall_reset");
    }
    args[0] = 109;
    args[1] = 5;
    if (signal_syscall(SYS_ALARM, args, 2) != 0) {
        return signal_test_fail("alarm_syscall_set");
    }
    args[1] = 3;
    previous = signal_syscall(SYS_ALARM, args, 2);
    if (previous < 3 || previous > 5) {
        return signal_test_fail("alarm_syscall_previous");
    }
    args[1] = 0;
    previous = signal_syscall(SYS_ALARM, args, 2);
    if (previous < 3 || previous > 5) {
        return signal_test_fail("alarm_syscall_cancel_previous");
    }
    args[1] = UINT64_MAX;
    if (signal_syscall(SYS_ALARM, args, 2) != 0) {
        return signal_test_fail("alarm_syscall_overflow");
    }
    args[1] = 0;
    previous = signal_syscall(SYS_ALARM, args, 2);
    if (previous <= 0) {
        return signal_test_fail("alarm_syscall_overflow_cancel");
    }

    serial_puts("RBOS_L3_SIGNAL_ALARM_OK SIG=");
    serial_write_hex((uint64_t)SIGALRM);
    serial_puts("\n");
    serial_puts("RBOS_L3_SIGNAL_ALARM_EDGE_OK ZERO=1 OVERFLOW=1 KILLSTATS=1\n");
    serial_puts("RBOS_L3_SIGNAL_ALARM_SYSCALL_OK SET=1 PREVIOUS=1 CANCEL=1 "
                "OVERFLOW=1\n");
    return 0;
}

static void dispatch_destroy_handler(int sig)
{
    (void)sig;
    dispatch_destroy_calls++;
    (void)signal_process_destroy(dispatch_destroy_target);
}

static int signal_test_dispatch_lifecycle(void)
{
    struct signal_process *process = signal_process_create(110);
    struct sigaction action;
    enum signal_delivery delivery;

    if (process == 0) {
        return signal_test_fail("dispatch_create");
    }
    memset(&action, 0, sizeof(action));
    action.handler = dispatch_destroy_handler;
    if (signal_sigaction(110, SIGUSR1, &action, 0) != 0 ||
        signal_kill(110, SIGUSR1) != 0) {
        return signal_test_fail("dispatch_setup");
    }

    dispatch_destroy_target = process;
    dispatch_destroy_calls = 0;
    delivery = signal_deliver(process);
    if (delivery != SIGNAL_DELIVERY_HANDLED) {
        return signal_test_fail("dispatch_deliver");
    }
    if (signal_dispatch_handler(process) != 0) {
        return signal_test_fail("dispatch_run");
    }
    if (dispatch_destroy_calls != 1) {
        return signal_test_fail("dispatch_destroy_calls");
    }
    if (signal_process_lookup(110) != 0) {
        return signal_test_fail("dispatch_slot_reused");
    }

    serial_puts("RBOS_L3_SIGNAL_DISPATCH_LIFECYCLE_OK DESTROY=1 REUSE=0\n");
    dispatch_destroy_target = 0;
    return 0;
}

static int signal_test_siginfo(void)
{
    struct signal_process *process = signal_process_create(111);
    struct sigaction action;
    struct sigaction invalid;
    uint64_t zero = 0;

    if (process == 0) {
        return signal_test_fail("siginfo_create");
    }
    if (signal_set_current(process) != 0 ||
        copy_to_user(signal_user, &zero, sizeof(zero)) != 0) {
        return signal_test_fail("siginfo_setup");
    }

    memset(&action, 0, sizeof(action));
    action.handler =
        (void (*)(int))(uintptr_t)selftest_siginfo_handler;
    action.flags = SA_SIGINFO;
    if (signal_sigaction(111, SIGUSR1, &action, 0) != 0) {
        return signal_test_fail("siginfo_action");
    }

    invalid = action;
    invalid.flags = SA_SIGINFO | (1u << 31);
    if (signal_sigaction(111, SIGUSR2, &invalid, 0) !=
        -(int64_t)SIGNAL_EINVAL) {
        return signal_test_fail("siginfo_unknown_flags");
    }

    siginfo_calls = 0;
    siginfo_signo_ok = 0;
    siginfo_args_ok = 0;
    if (signal_raise(SIGUSR1) != 0 ||
        signal_deliver(process) != SIGNAL_DELIVERY_HANDLED ||
        signal_dispatch_handler(process) != 0) {
        return signal_test_fail("siginfo_dispatch");
    }
    if (siginfo_calls != 1 || siginfo_signo_ok == 0 ||
        siginfo_args_ok == 0) {
        return signal_test_fail("siginfo_abi");
    }

    serial_puts("RBOS_L3_SIGNAL_SIGINFO_OK SIG=");
    serial_write_hex((uint64_t)SIGUSR1);
    serial_puts(" ARGS=3 FLAGS=1\n");

    (void)signal_process_destroy(process);
    return 0;
}

static int signal_test_real_user_context(void)
{
    struct signal_process *process = signal_process_create(112);
    struct sigaction action;
    struct signal_context resume;
    volatile int phase = 0;
    uint64_t before = 0;
    uint64_t after = 0;
    uint64_t zero = 0;

    if (process == 0) {
        return signal_test_fail("realctx_create");
    }
    if (signal_set_current(process) != 0 ||
        copy_to_user(signal_user, &zero, sizeof(zero)) != 0) {
        return signal_test_fail("realctx_setup");
    }

    memset(&action, 0, sizeof(action));
    action.handler = signal_user_handler;
    action.flags = 0;
    if (signal_sigaction(112, SIGUSR1, &action, 0) != 0) {
        return signal_test_fail("realctx_action");
    }

    real_context_resumed = 0;
    signal_context_capture(&resume);

    if (phase == 0) {
        phase = 1;
        if (copy_from_user(&before, signal_user, sizeof(before)) != 0) {
            return signal_test_fail("realctx_before");
        }
        if (signal_process_use_real_context(process, &resume) != 0 ||
            signal_raise(SIGUSR1) != 0 ||
            signal_deliver(process) != SIGNAL_DELIVERY_HANDLED) {
            return signal_test_fail("realctx_deliver");
        }
        /*
         * A live user context is entered with the real CPU register set.
         * sigreturn resumes the captured context, so this call never
         * returns; execution continues below with phase == 1.
         */
        (void)signal_dispatch_handler(process);
        return signal_test_fail("realctx_dispatch_returned");
    }

    real_context_resumed = 1;
    if (copy_from_user(&after, signal_user, sizeof(after)) != 0) {
        return signal_test_fail("realctx_after");
    }
    if (after != before + 1) {
        return signal_test_fail("realctx_user_code");
    }
    if (process->in_handler != 0 || process->sigreturns == 0) {
        return signal_test_fail("realctx_sigreturn");
    }

    serial_puts("RBOS_L3_SIGNAL_REAL_CONTEXT_OK CAPTURE=1 RESTORE=1 "
                "USER_CODE=1\n");

    (void)signal_process_destroy(process);
    return 0;
}

static int signal_test_handler_space(void)
{
    struct signal_process *process = signal_process_create(113);
    struct sigaction action;
    uint64_t zero = 0;

    signal_other_space = mmap_space_create();
    if (process == 0 || signal_other_space == 0) {
        return signal_test_fail("space_create");
    }
    signal_other_exec = (uint8_t *)mmap_anon(
        signal_other_space, MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (signal_other_exec == 0) {
        return signal_test_fail("space_map");
    }
    if (mmap_set_current_space(signal_other_space) != 0 ||
        copy_to_user(signal_other_exec, &zero, sizeof(zero)) != 0 ||
        mmap_mprotect(signal_other_space, signal_other_exec, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_EXEC) != 0 ||
        mmap_set_current_space(signal_space) != 0) {
        return signal_test_fail("space_exec");
    }

    if (signal_handler_valid_in_space(signal_space, signal_user_exec) == 0 ||
        signal_handler_valid_in_space(signal_other_space,
                                      signal_user_exec) != 0 ||
        signal_handler_valid_in_space(signal_other_space,
                                      signal_other_exec) == 0) {
        return signal_test_fail("space_isolation");
    }

    /*
     * A process bound to another address space must not accept a handler
     * that only exists in the current (test) space.
     */
    if (signal_set_current(process) != 0 ||
        signal_process_bind_space(process, signal_other_space) != 0 ||
        signal_stage_action(signal_user, signal_user_handler, 0, 0) != 0) {
        return signal_test_fail("space_bind");
    }
    memset(&action, 0, sizeof(action));
    if (signal_sigaction(113, SIGUSR1, &action, 0) != 0) {
        return signal_test_fail("space_reset_action");
    }
    if (signal_sigaction(113, SIGUSR1, 0, 0) != 0) {
        return signal_test_fail("space_noop");
    }

    {
        struct signal_process *self = signal_current();
        struct sigaction staged;

        if (self == 0 ||
            copy_from_user(&staged, signal_user, sizeof(staged)) != 0) {
            return signal_test_fail("space_stage_read");
        }
        if (signal_handler_valid_in_space(signal_other_space,
                                          staged.handler) != 0) {
            return signal_test_fail("space_handler_should_reject");
        }
    }

    serial_puts("RBOS_L3_SIGNAL_HANDLER_SPACE_OK BOUND=1 CROSS_REJECT=1\n");

    (void)signal_process_bind_space(process, signal_space);
    (void)signal_process_destroy(process);
    return 0;
}

int signal_selftest(void)
{
    struct signal_process *main_process = 0;
    struct signal_process *order = 0;
    struct sigaction action;
    const struct signal_stats *stats;
    uint64_t pending = 0;

    if (signal_user_setup() != 0) {
        return -1;
    }
    if (signal_test_mask(&main_process) != 0) {
        return -1;
    }
    if (signal_test_handler_sigreturn(main_process) != 0) {
        return -1;
    }
    if (signal_test_ignore_reset(main_process) != 0) {
        return -1;
    }
    if (signal_test_defaults() != 0) {
        return -1;
    }
    if (signal_test_syscalls(main_process) != 0) {
        return -1;
    }
    if (signal_test_job_control() != 0) {
        return -1;
    }
    if (signal_test_alarm() != 0) {
        return -1;
    }
    if (signal_test_dispatch_lifecycle() != 0) {
        return -1;
    }
    if (signal_test_siginfo() != 0) {
        return -1;
    }
    if (signal_test_real_user_context() != 0) {
        return -1;
    }
    if (signal_test_handler_space() != 0) {
        return -1;
    }

    order = signal_process_create(106);
    if (order == 0) {
        return signal_test_fail("order_create");
    }

    memset(&action, 0, sizeof(action));
    action.handler = SIG_IGN;
    if (signal_sigaction(106, SIGUSR1, &action, 0) != 0 ||
        signal_sigaction(106, SIGUSR2, &action, 0) != 0) {
        return signal_test_fail("order_action");
    }
    if (signal_procmask(106, SIG_BLOCK, sbit(SIGUSR1) | sbit(SIGUSR2), 0) !=
        0) {
        return signal_test_fail("order_block");
    }
    if (signal_kill(106, SIGUSR2) != 0 || signal_kill(106, SIGUSR1) != 0) {
        return signal_test_fail("order_kill");
    }
    if (signal_procmask(106, SIG_UNBLOCK,
                        sbit(SIGUSR1) | sbit(SIGUSR2), 0) != 0) {
        return signal_test_fail("order_unblock");
    }
    if (signal_deliver(order) != SIGNAL_DELIVERY_IGNORED ||
        order->last_signal != SIGUSR1) {
        return signal_test_fail("order_first");
    }
    if (signal_deliver(order) != SIGNAL_DELIVERY_IGNORED ||
        order->last_signal != SIGUSR2) {
        return signal_test_fail("order_second");
    }
    if (order->pending_count != 0) {
        return signal_test_fail("order_drained");
    }

    if (signal_pending_set(101, &pending) != 0) {
        return signal_test_fail("pending_final");
    }
    if (signal_set_current(0) != 0) {
        return signal_test_fail("current_clear");
    }

    stats = signal_get_stats();
    serial_puts("RBOS_L3_SIGNAL_SELFTEST_OK PROCESSES=");
    serial_write_hex(stats->processes);
    serial_puts(" RAISED=");
    serial_write_hex(stats->raised);
    serial_puts(" HANDLED=");
    serial_write_hex(stats->handler_calls);
    serial_puts(" SIGRETURN=");
    serial_write_hex(stats->sigreturns);
    serial_puts(" TERMINATED=");
    serial_write_hex(stats->terminated);
    serial_puts(" STOPPED=");
    serial_write_hex(stats->stopped);
    serial_puts(" CONTINUED=");
    serial_write_hex(stats->continued);
    serial_puts(" IGNORED=");
    serial_write_hex(stats->ignored);
    serial_puts(" PENDING=");
    serial_write_hex(pending);
    serial_puts("\n");
    serial_flush();

    for (int pid = 101; pid <= 109; ++pid) {
        (void)signal_process_destroy_pid(pid);
    }

    return 0;
}
