#ifndef RBOS_SCHED_SIGNAL_H
#define RBOS_SCHED_SIGNAL_H

#include <stdint.h>
#include <stddef.h>

#define SIGNAL_NSIG 32
#define SIGNAL_MAX_PROCESSES 64
#define SIGNAL_PID_MAX 0x7FFFFFFF
#define SIGNAL_HANDLER_DEPTH 4
#define SIGNAL_HANDLER_STACK_BYTES 2048

struct mmap_space;

#define SIGHUP 1
#define SIGINT 2
#define SIGQUIT 3
#define SIGILL 4
#define SIGTRAP 5
#define SIGABRT 6
#define SIGBUS 7
#define SIGFPE 8
#define SIGKILL 9
#define SIGUSR1 10
#define SIGSEGV 11
#define SIGUSR2 12
#define SIGPIPE 13
#define SIGALRM 14
#define SIGTERM 15
#define SIGCHLD 17
#define SIGCONT 18
#define SIGSTOP 19
#define SIGTSTP 20
#define SIGTTIN 21
#define SIGTTOU 22
#define SIGURG 23
#define SIGWINCH 28

#define SIG_DFL ((void (*)(int))0)
#define SIG_IGN ((void (*)(int))1)
#define SIG_ERR ((void (*)(int))-1)

#define SIG_BLOCK 0
#define SIG_UNBLOCK 1
#define SIG_SETMASK 2

#define SA_NOCLDSTOP (1u << 0)
#define SA_NOCLDWAIT (1u << 1)
#define SA_SIGINFO (1u << 2)
#define SA_ONSTACK (1u << 3)
#define SA_RESTART (1u << 4)
#define SA_NODEFER (1u << 5)
#define SA_RESETHAND (1u << 6)
#define SA_RESTORER (1u << 7)

#define SIGNAL_SA_SUPPORTED_MASK                                              \
    (SA_NOCLDSTOP | SA_NOCLDWAIT | SA_SIGINFO | SA_ONSTACK | SA_RESTART |     \
     SA_NODEFER | SA_RESETHAND | SA_RESTORER)

#define SIGNAL_EPERM 1
#define SIGNAL_ESRCH 3
#define SIGNAL_EFAULT 14
#define SIGNAL_EINVAL 22

#define SYS_KILL 64
#define SYS_RAISE 65
#define SYS_SIGACTION 66
#define SYS_SIGPROCMASK 67
#define SYS_SIGRETURN 68
#define SYS_SIGPENDING 69
#define SYS_ALARM 70

struct signal_context {
    uint64_t rip;
    uint64_t rsp;
    uint64_t rflags;
    uint64_t rax;
    uint64_t rbx;
    uint64_t rcx;
    uint64_t rdx;
    uint64_t rsi;
    uint64_t rdi;
    uint64_t rbp;
    uint64_t r8;
    uint64_t r9;
    uint64_t r10;
    uint64_t r11;
    uint64_t r12;
    uint64_t r13;
    uint64_t r14;
    uint64_t r15;
};

struct sigaction {
    void (*handler)(int);
    uint32_t flags;
    uint32_t mask;
    void (*restorer)(void);
};

struct signal_siginfo {
    int32_t si_signo;
    int32_t si_errno;
    int32_t si_code;
    int32_t si_pad;
    uint64_t si_addr;
};

struct signal_ucontext {
    uint64_t uc_flags;
    struct signal_context uc_context;
    uint64_t uc_sigmask;
};

enum signal_delivery {
    SIGNAL_DELIVERY_NONE = 0,
    SIGNAL_DELIVERY_HANDLED = 1,
    SIGNAL_DELIVERY_IGNORED = 2,
    SIGNAL_DELIVERY_TERMINATED = 3,
    SIGNAL_DELIVERY_STOPPED = 4,
    SIGNAL_DELIVERY_CONTINUED = 5
};

struct signal_saved_frame {
    struct signal_context context;
    uint64_t blocked;
    int signal;
    void (*handler)(int);
    uint32_t flags;
    int live_context;
};

struct signal_process {
    int used;
    int pid;
    uint32_t generation;
    int uid;
    int parent_pid;
    int privileged;
    struct mmap_space *space;
    struct sigaction actions[SIGNAL_NSIG];
    uint64_t pending;
    uint64_t blocked;
    uint32_t pending_count;
    struct signal_context context;
    struct signal_siginfo siginfo;
    struct signal_ucontext ucontext;
    struct signal_saved_frame frames[SIGNAL_HANDLER_DEPTH];
    uint8_t handler_stack[SIGNAL_HANDLER_STACK_BYTES];
    int real_context;
    int frame_depth;
    int in_handler;
    int active_signal;
    void (*active_handler)(int);
    uint32_t active_flags;
    uint32_t dispatch_refs;
    int destroy_pending;
    int stopped;
    int terminated;
    int last_signal;
    enum signal_delivery last_delivery;
    uint64_t alarm_deadline;
    int alarm_armed;
    uint32_t raised;
    uint32_t handled;
    uint32_t ignored;
    uint32_t default_actions;
    uint32_t sigreturns;
};

struct signal_stats {
    uint64_t processes;
    uint64_t raised;
    uint64_t killed;
    uint64_t delivered;
    uint64_t handler_calls;
    uint64_t ignored;
    uint64_t default_actions;
    uint64_t stopped;
    uint64_t continued;
    uint64_t terminated;
    uint64_t sigreturns;
};

int signal_init(void);
struct signal_process *signal_process_create(int pid);
int signal_process_destroy(struct signal_process *process);
struct signal_process *signal_process_lookup(int pid);
int signal_process_destroy_pid(int pid);
int signal_process_configure(struct signal_process *process, int uid,
                             int parent_pid, int privileged);
uint32_t signal_process_generation(struct signal_process *process);
struct signal_process *signal_current(void);
int signal_set_current(struct signal_process *process);
int signal_set_current_pid(int pid);

int signal_valid(int sig);
int signal_catchable(int sig);
int signal_handler_valid(const void *handler);
int signal_handler_valid_in_space(struct mmap_space *space,
                                  const void *handler);
int signal_handler_is_user(const void *handler);
const char *signal_name(int sig);
int signal_process_bind_space(struct signal_process *process,
                              struct mmap_space *space);
int signal_process_use_real_context(struct signal_process *process,
                                    const struct signal_context *context);

int signal_sigaction(int pid, int sig, const struct sigaction *action,
                     struct sigaction *old_action);
int signal_procmask(int pid, int how, uint64_t set, uint64_t *old_set);
int signal_kill(int pid, int sig);
int signal_raise(int sig);
int signal_pending_set(int pid, uint64_t *set);
int signal_pending_blocked_set(int pid, uint64_t *set);
int signal_process_set_uid(int pid, int uid);
int signal_current_uid(void);
enum signal_delivery signal_deliver(struct signal_process *process);
int signal_dispatch_handler(struct signal_process *process);
int signal_sigreturn(struct signal_process *process);
int64_t signal_alarm(int pid, uint64_t ticks);
void signal_tick(void);

void signal_context_capture(struct signal_context *context);
void signal_context_restore(const struct signal_context *context);
void signal_handler_restorer(void);
void signal_handler_restorer_c(void);

int64_t signal_syscall(int number, const uint64_t *args, int argc);
const struct signal_stats *signal_get_stats(void);
int signal_last_error(void);

#endif
