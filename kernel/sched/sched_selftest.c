#include "sched_selftest.h"
#include "chase_lev.h"
#include "entropy.h"
#include "futex.h"
#include "memutil.h"
#include "mmap.h"
#include "sched.h"
#include "serial.h"
#include "signal.h"
#include "uaccess.h"
#include "userland.h"

extern void kernel_poweroff(void);

#define DEMO_FIBERS 3
#define DEMO_TICKS 200

static const char *const fiber_markers[DEMO_FIBERS] = {
    "RBOS_L3_FIBER_A ",
    "RBOS_L3_FIBER_B ",
    "RBOS_L3_FIBER_C "
};

static volatile uint64_t fiber_counts[DEMO_FIBERS];
static volatile uint64_t entropy_reader_checksums[DEMO_FIBERS];
static volatile uint64_t entropy_reader_bytes[DEMO_FIBERS];
static volatile uint64_t entropy_reader_distinct[DEMO_FIBERS];
static volatile int entropy_concurrency_ok;
static volatile uint64_t demo_deadline;
static volatile int fault_victim_ran;
static volatile uint32_t *futex_word;
static volatile uint32_t *futex_space_auth_word;
static volatile int futex_waiter_ran;
static volatile int futex_waiter_woken;
static volatile int futex_wake_ok;
static volatile int futex_auth_ok;
static volatile int futex_space_auth_ok;
static volatile uint32_t *futex_signal_word;
static volatile uint32_t futex_signal_waiter_tid;
static volatile uint32_t futex_signal_waiter_pid;
static volatile int futex_signal_waiter_ran;
static volatile int futex_signal_waiter_intr;
static volatile int futex_signal_kill_ok;

static volatile uint32_t *robust_futex_word;
static volatile uint32_t robust_futex_value;
static volatile uint32_t robust_waiter_tid;
static volatile int robust_owner_ready;
static volatile int robust_owner_exit_ok;
static volatile int robust_waiter_ok;

static struct futex_pi_mutex pi_mutex;
static volatile uint32_t *pi_word;
static volatile int pi_ready;
static volatile int pi_contender_started;
static volatile int pi_contender_ok;
static volatile int pi_owner_ok;
static volatile int pi_auth_ok;
static volatile int pi_writefail_ok;
static volatile uint32_t pi_contender_tid;
static volatile uint32_t pi_contender_pid;
static volatile int pi_signal_phase;
static volatile int pi_signal_contender_started;
static volatile int pi_signal_contender_ok;
static volatile int pi_signal_owner_ok;
static volatile int pi_owner_exit_waiter_started;
static volatile int pi_owner_exit_waiter_ok;
static volatile int pi_owner_exit_ready;

#define FUTEX_STRESS_ROUNDS 8
static volatile uint32_t *futex_stress_word;
static volatile uint32_t futex_stress_waiter_round;
static volatile uint32_t futex_stress_waiter_done;
static volatile int futex_stress_waiter_ok;
static volatile int futex_stress_waker_ok;

static volatile int signal_lifecycle_target_started;
static volatile uint32_t signal_lifecycle_target_pid;
static volatile int signal_lifecycle_target_release;
static volatile int signal_lifecycle_current_ok;
static volatile int signal_lifecycle_controller_ok;
static volatile int signal_lifecycle_child_started;
static volatile uint32_t signal_lifecycle_child_pid;
static volatile int signal_lifecycle_sigchld_ok;
static volatile int signal_delivery_target_started;
static volatile uint32_t signal_delivery_target_pid;
static volatile uint32_t signal_delivery_target_tid;
static volatile int signal_delivery_target_release;
static volatile int signal_delivery_handler_calls;
static volatile int signal_delivery_handler_ok;
static volatile int signal_delivery_uid_ok;
static volatile int signal_delivery_controller_ok;

static volatile uint32_t *futex_alarm_word;
static volatile uint32_t futex_alarm_waiter_tid;
static volatile uint32_t futex_alarm_waiter_pid;
static volatile int futex_alarm_waiter_started;
static volatile int futex_alarm_waiter_intr;
static volatile int futex_alarm_controller_ok;

static void futex_test_halt(const char *marker, const char *stage)
    __attribute__((noreturn));

static void futex_test_halt(const char *marker, const char *stage)
{
    serial_puts(marker);
    if (stage != 0) {
        serial_puts(" ");
        serial_puts(stage);
    }
    serial_puts("\n");
    serial_flush();
    for (;;) {
        sched_yield();
    }
}

static void demo_fiber(void *arg)
{
    uint32_t index = (uint32_t)(uintptr_t)arg;
    uint64_t last_tick = ~0ULL;

    while (sched_ticks() < demo_deadline) {
        uint64_t tick = sched_ticks();

        if (tick != last_tick) {
            uint64_t flags;

            last_tick = tick;

            if (entropy_ready() != 0) {
                uint8_t random_bytes[ENTROPY_BLOCK_BYTES];
                int random_status = entropy_getrandom(random_bytes,
                                                      sizeof(random_bytes));

                if (random_status == (int)sizeof(random_bytes)) {
                    uint64_t checksum = 14695981039346656037ULL;
                    uint32_t distinct = 0;

                    for (uint32_t byte = 0; byte < sizeof(random_bytes);
                         ++byte) {
                        uint32_t seen = 0;

                        checksum =
                            (checksum * 1099511628211ULL) ^ random_bytes[byte];
                        for (uint32_t prior = 0; prior < byte; ++prior) {
                            if (random_bytes[prior] == random_bytes[byte]) {
                                seen = 1;
                                break;
                            }
                        }
                        if (seen == 0) {
                            distinct++;
                        }
                    }
                    entropy_reader_checksums[index] = checksum;
                    entropy_reader_bytes[index] +=
                        (uint64_t)random_status;
                    entropy_reader_distinct[index] = distinct;
                }
            }

            flags = sched_irq_save();
            serial_puts(fiber_markers[index]);
            serial_write_hex(tick);
            serial_puts("\n");
            fiber_counts[index]++;
            sched_irq_restore(flags);
        }

        __asm__ volatile("pause");
    }

    for (;;) {
        sched_yield();
    }
}

static void fault_victim(void *arg)
{
    (void)arg;

    fault_victim_ran = 1;
    serial_puts("RBOS_L3_FAULT_VICTIM_START\n");
    serial_flush();
    (void)sched_user_fault(0xDEADBEEFULL, 0x6ULL);
}

static void futex_waiter_fiber(void *arg)
{
    int result;

    (void)arg;

    futex_waiter_ran = 1;
    serial_puts("RBOS_L3_FUTEX_WAITER_START\n");
    serial_flush();

    result = futex_wait(futex_word, 0, FUTEX_BITSET_MATCH_ANY);
    if (result == FUTEX_OK) {
        futex_waiter_woken = 1;
        serial_puts("RBOS_L3_FUTEX_WAITER_WOKEN\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_WAITER_FAIL\n");
    }
    serial_flush();

    (void)sched_set_priority(sched_current_tid(), SCHED_PRIORITY_LOW);

    for (;;) {
        sched_yield();
    }
}

static void futex_waker_fiber(void *arg)
{
    uint32_t ready = 0;
    uint32_t value = 1;
    struct mmap_space *space;
    uint32_t own_space;
    uint32_t foreign_space;
    int woken;

    (void)arg;

    space = mmap_current_space_get();
    own_space = space == 0 ? 0u : space->id;
    foreign_space = own_space + 1000u;
    if (own_space != 0 && foreign_space != own_space &&
        futex_wait_enqueue_in_space(futex_space_auth_word, 0,
                                    sched_current_tid(), sched_current_pid(),
                                    FUTEX_BITSET_MATCH_ANY,
                                    foreign_space) == -FUTEX_EINVAL &&
        futex_wake_in_space(futex_space_auth_word, 1,
                            FUTEX_BITSET_MATCH_ANY,
                            foreign_space) == -FUTEX_EINVAL &&
        futex_wait_enqueue_in_space(futex_space_auth_word, 0,
                                    sched_current_tid(), sched_current_pid(),
                                    FUTEX_BITSET_MATCH_ANY, own_space) == 0 &&
        futex_wake_in_space(futex_space_auth_word, 1,
                            FUTEX_BITSET_MATCH_ANY, own_space) == 1) {
        futex_space_auth_ok = 1;
        serial_puts("RBOS_L3_FUTEX_SPACE_AUTH_OK\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_SPACE_AUTH_FAIL\n");
    }
    serial_flush();

    if (futex_robust_register((int)sched_current_pid(), 0, 0) ==
            -FUTEX_EINVAL &&
        futex_robust_register(0x1FFFFFFF, 0, 0) == -FUTEX_EINVAL &&
        futex_robust_add(0x1FFFFFFF, futex_word) == -FUTEX_EINVAL &&
        futex_robust_cleanup(0x1FFFFFFF) == -FUTEX_EINVAL) {
        futex_auth_ok = 1;
        serial_puts("RBOS_L3_FUTEX_AUTH_OK\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_AUTH_FAIL\n");
    }
    serial_flush();

    while (sched_ticks() < demo_deadline) {
        if (futex_waiter_ran != 0 &&
            futex_address_depth(futex_word) != 0) {
            ready = 1;
            break;
        }
        sched_yield();
    }

    if (ready == 0) {
        serial_puts("RBOS_L3_FUTEX_WAKE_FAIL\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    (void)copy_to_user((void *)(uintptr_t)futex_word, &value,
                       sizeof(value));
    woken = futex_wake(futex_word, 1, FUTEX_BITSET_MATCH_ANY);
    if (woken == 1) {
        futex_wake_ok = 1;
        serial_puts("RBOS_L3_FUTEX_WAKE_OK\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_WAKE_FAIL\n");
    }
    serial_flush();

    for (;;) {
        sched_yield();
    }
}

static void ignore_sigterm_for_self(void)
{
    struct sigaction action;

    memset(&action, 0, sizeof(action));
    action.handler = SIG_IGN;
    (void)signal_sigaction((int)sched_current_pid(), SIGTERM, &action, 0);
}

static void futex_signal_waiter_fiber(void *arg)
{
    int result;

    (void)arg;

    ignore_sigterm_for_self();
    futex_signal_waiter_tid = sched_current_tid();
    futex_signal_waiter_pid = sched_current_pid();
    futex_signal_waiter_ran = 1;
    serial_puts("RBOS_L3_FUTEX_SIGNAL_WAITER_START\n");
    serial_flush();

    result = futex_wait(futex_signal_word, 0, FUTEX_BITSET_MATCH_ANY);
    if (result == -FUTEX_EINTR) {
        futex_signal_waiter_intr = 1;
        serial_puts("RBOS_L3_FUTEX_SIGNAL_WAITER_INTR\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_SIGNAL_WAITER_FAIL\n");
    }
    serial_flush();

    (void)sched_set_priority(sched_current_tid(), SCHED_PRIORITY_LOW);

    for (;;) {
        sched_yield();
    }
}

static void futex_signal_killer_fiber(void *arg)
{
    struct signal_process *process;

    (void)arg;

    while (sched_ticks() < demo_deadline) {
        if (futex_signal_waiter_tid != 0 &&
            sched_tid_is_blocked(futex_signal_waiter_tid) != 0) {
            break;
        }
        sched_yield();
    }

    if (futex_signal_waiter_tid == 0 ||
        sched_tid_is_blocked(futex_signal_waiter_tid) == 0) {
        serial_puts("RBOS_L3_FUTEX_SIGNAL_KILL_FAIL waiter\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    process = signal_process_lookup((int)futex_signal_waiter_pid);
    if (process == 0) {
        process = signal_process_create((int)futex_signal_waiter_pid);
    }
    if (process == 0 ||
        signal_kill((int)futex_signal_waiter_pid, SIGTERM) != 0) {
        serial_puts("RBOS_L3_FUTEX_SIGNAL_KILL_FAIL signal\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    futex_signal_kill_ok = 1;
    serial_puts("RBOS_L3_FUTEX_SIGNAL_KILL_OK\n");
    serial_flush();

    for (;;) {
        sched_yield();
    }
}

static void futex_alarm_waiter_fiber(void *arg)
{
    struct sigaction action;
    int result;

    (void)arg;

    memset(&action, 0, sizeof(action));
    action.handler = SIG_IGN;
    (void)signal_sigaction((int)sched_current_pid(), SIGALRM, &action, 0);

    futex_alarm_waiter_tid = sched_current_tid();
    futex_alarm_waiter_pid = sched_current_pid();
    futex_alarm_waiter_started = 1;
    serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_WAITER_START\n");
    serial_flush();

    result = futex_wait(futex_alarm_word, 0, FUTEX_BITSET_MATCH_ANY);
    if (result == -FUTEX_EINTR) {
        futex_alarm_waiter_intr = 1;
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_INTR\n");
    } else {
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_FAIL wait\n");
    }
    serial_flush();

    sched_exit();
}

static void futex_alarm_controller_fiber(void *arg)
{
    struct signal_process *process;
    uint64_t start;

    (void)arg;

    start = sched_ticks();
    while (futex_alarm_waiter_started == 0 &&
           sched_ticks() < start + 60) {
        sched_yield();
    }
    if (futex_alarm_waiter_tid == 0) {
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_FAIL start\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    start = sched_ticks();
    while (sched_tid_is_blocked(futex_alarm_waiter_tid) == 0 &&
           sched_ticks() < start + 60) {
        sched_yield();
    }

    process = signal_process_lookup((int)futex_alarm_waiter_pid);
    if (process == 0) {
        process = signal_process_create((int)futex_alarm_waiter_pid);
    }
    if (process == 0 || sched_tid_is_blocked(futex_alarm_waiter_tid) == 0 ||
        signal_alarm((int)futex_alarm_waiter_pid, 2) != 0) {
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_FAIL arm\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    start = sched_ticks();
    while (futex_alarm_waiter_intr == 0 && sched_ticks() < start + 60) {
        sched_yield();
    }

    if (futex_alarm_waiter_intr != 0) {
        futex_alarm_controller_ok = 1;
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_OK WAKE=1\n");
    } else {
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_FAIL wake\n");
    }
    serial_flush();

    sched_exit();
}

static void robust_owner_fiber(void *arg)
{
    uint32_t pid = sched_current_pid();
    uint32_t value = pid | FUTEX_WAITERS;

    (void)arg;

    robust_futex_value = value;
    if (copy_to_user((void *)(uintptr_t)robust_futex_word, &value,
                     sizeof(value)) != 0 ||
        futex_robust_register((int)pid, (uintptr_t)robust_futex_word, 1) !=
            0 ||
        futex_robust_add((int)pid, robust_futex_word) != 0) {
        serial_puts("RBOS_L3_FUTEX_ROBUST_OWNER_FAIL setup\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    robust_owner_ready = 1;
    serial_puts("RBOS_L3_FUTEX_ROBUST_OWNER_READY\n");
    serial_flush();

    while (sched_ticks() < demo_deadline) {
        if (robust_waiter_tid != 0 &&
            sched_tid_is_blocked(robust_waiter_tid) != 0) {
            break;
        }
        sched_yield();
    }

    if (robust_waiter_tid == 0 ||
        sched_tid_is_blocked(robust_waiter_tid) == 0) {
        serial_puts("RBOS_L3_FUTEX_ROBUST_OWNER_FAIL waiter\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    robust_owner_exit_ok = 1;
    serial_puts("RBOS_L3_FUTEX_ROBUST_OWNER_EXIT\n");
    serial_flush();
    sched_exit();
}

static void robust_waiter_fiber(void *arg)
{
    int result;

    (void)arg;

    robust_waiter_tid = sched_current_tid();
    while (sched_ticks() < demo_deadline && robust_owner_ready == 0) {
        sched_yield();
    }
    if (robust_owner_ready == 0) {
        serial_puts("RBOS_L3_FUTEX_ROBUST_WAITER_FAIL ready\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    serial_puts("RBOS_L3_FUTEX_ROBUST_WAITER_START\n");
    serial_flush();

    result = futex_wait(robust_futex_word, robust_futex_value,
                        FUTEX_BITSET_MATCH_ANY);
    if (result == FUTEX_OK) {
        robust_waiter_ok = 1;
        serial_puts("RBOS_L3_FUTEX_ROBUST_WAITER_WOKEN\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_ROBUST_WAITER_FAIL wait\n");
    }
    serial_flush();

    (void)sched_set_priority(sched_current_tid(), SCHED_PRIORITY_LOW);

    for (;;) {
        sched_yield();
    }
}

static void pi_owner_fiber(void *arg)
{
    uint32_t tid = sched_current_tid();
    struct mmap_space *space = mmap_current_space_get();
    struct signal_process *process;
    uintptr_t page;

    (void)arg;

    if (futex_pi_init(&pi_mutex, pi_word) != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL init\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }
    if (futex_pi_lock(&pi_mutex, tid, 4, 0) != FUTEX_OK) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL lock\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    pi_ready = 1;
    serial_puts("RBOS_L3_FUTEX_PI_OWNER\n");
    serial_flush();

    if (futex_pi_lock(&pi_mutex, tid + 1u, 4, 0) == -FUTEX_EPERM &&
        futex_pi_unlock(&pi_mutex, tid + 1u) == -FUTEX_EPERM &&
        futex_pi_lock(&pi_mutex, tid, 4, 2) == -FUTEX_EINVAL) {
        pi_auth_ok = 1;
        serial_puts("RBOS_L3_FUTEX_PI_AUTH_OK\n");
    } else {
        serial_puts("RBOS_L3_FUTEX_PI_AUTH_FAIL\n");
    }
    serial_flush();

    while (sched_ticks() < demo_deadline) {
        if (pi_contender_started != 0 &&
            sched_tid_is_blocked(pi_contender_tid) != 0 &&
            pi_mutex.waiter_count == 1) {
            break;
        }
        sched_yield();
    }

    if (pi_mutex.owner_priority != 1 ||
        pi_mutex.waiter_count != 1) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL boost\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    page = (uintptr_t)pi_word & ~(uintptr_t)(MMAP_PAGE_SIZE - 1ULL);
    if (space == 0 ||
        mmap_mprotect(space, (void *)page, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ) != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL readonly\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }
    if (futex_pi_unlock(&pi_mutex, tid) != -FUTEX_EINVAL ||
        pi_mutex.owner_tid != tid || pi_mutex.waiter_count != 1) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL writefail\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }
    if (mmap_mprotect(space, (void *)page, MMAP_PAGE_SIZE,
                      MMAP_PROT_READ | MMAP_PROT_WRITE) != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL writable\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }
    pi_writefail_ok = 1;
    serial_puts("RBOS_L3_FUTEX_PI_WRITEFAIL_OK\n");
    serial_flush();

    if (futex_pi_unlock(&pi_mutex, tid) != (int)pi_contender_tid) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL handoff\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    pi_owner_ok = 1;
    serial_puts("RBOS_L3_FUTEX_PI_OWNER_DONE\n");
    serial_flush();

    while (sched_ticks() < demo_deadline &&
           (pi_contender_ok == 0 || pi_mutex.owner_tid != 0)) {
        sched_yield();
    }
    if (pi_contender_ok == 0 || pi_mutex.owner_tid != 0) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "drain");
    }
    if (futex_pi_lock(&pi_mutex, tid, 4, 0) != FUTEX_OK) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "relock");
    }

    pi_signal_phase = 1;
    while (sched_ticks() < demo_deadline) {
        if (pi_signal_contender_started != 0 &&
            sched_tid_is_blocked(pi_contender_tid) != 0 &&
            pi_mutex.waiter_count == 1) {
            break;
        }
        sched_yield();
    }
    if (pi_signal_contender_started == 0 ||
        sched_tid_is_blocked(pi_contender_tid) == 0 ||
        pi_mutex.waiter_count != 1) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "blocked");
    }

    process = signal_process_lookup((int)pi_contender_pid);
    if (process == 0) {
        process = signal_process_create((int)pi_contender_pid);
    }
    if (process == 0 ||
        signal_kill((int)pi_contender_pid, SIGTERM) != 0) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "signal");
    }

    while (sched_ticks() < demo_deadline &&
           pi_signal_contender_ok == 0) {
        sched_yield();
    }
    if (pi_signal_contender_ok == 0) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "interrupt");
    }
    if (futex_pi_unlock(&pi_mutex, tid) != 0 ||
        pi_mutex.owner_tid != 0 || pi_mutex.waiter_count != 0) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "unlock");
    }

    pi_signal_owner_ok = 1;
    serial_puts("RBOS_L3_FUTEX_PI_SIGNAL_OK\n");
    serial_flush();

    if (futex_pi_lock(&pi_mutex, tid, 4, 0) != FUTEX_OK) {
        futex_test_halt("RBOS_L3_FUTEX_PI_OWNER_EXIT_FAIL", "relock");
    }

    pi_signal_phase = 2;
    while (sched_ticks() < demo_deadline) {
        if (pi_owner_exit_waiter_started != 0 &&
            sched_tid_is_blocked(pi_contender_tid) != 0 &&
            pi_mutex.waiter_count == 1) {
            break;
        }
        sched_yield();
    }
    if (pi_owner_exit_waiter_started == 0 ||
        sched_tid_is_blocked(pi_contender_tid) == 0 ||
        pi_mutex.waiter_count != 1) {
        futex_test_halt("RBOS_L3_FUTEX_PI_OWNER_EXIT_FAIL", "blocked");
    }

    pi_owner_exit_ready = 1;
    serial_puts("RBOS_L3_FUTEX_PI_OWNER_EXIT\n");
    serial_flush();
    sched_exit();
}

static void pi_contender_fiber(void *arg)
{
    uint32_t tid = sched_current_tid();
    int result;

    (void)arg;

    ignore_sigterm_for_self();
    pi_contender_tid = tid;
    pi_contender_pid = sched_current_pid();
    while (sched_ticks() < demo_deadline && pi_ready == 0) {
        sched_yield();
    }
    if (pi_ready == 0) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL ready\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    pi_contender_started = 1;
    serial_puts("RBOS_L3_FUTEX_PI_CONTENDER_START\n");
    serial_flush();

    result = futex_pi_lock(&pi_mutex, tid, 1, 1);
    if (result != FUTEX_OK) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL blocked\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    if (futex_pi_unlock(&pi_mutex, tid) != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_FAIL unlock\n");
        serial_flush();
        for (;;) {
            sched_yield();
        }
    }

    pi_contender_ok = 1;
    serial_puts("RBOS_L3_FUTEX_PI_CONTENDER_DONE\n");
    serial_flush();

    while (sched_ticks() < demo_deadline && pi_signal_phase != 1) {
        sched_yield();
    }
    if (pi_signal_phase != 1) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "phase");
    }

    pi_signal_contender_started = 1;
    serial_puts("RBOS_L3_FUTEX_PI_SIGNAL_WAITER_START\n");
    serial_flush();

    result = futex_pi_lock(&pi_mutex, tid, 1, 1);
    if (result != -FUTEX_EINTR) {
        futex_test_halt("RBOS_L3_FUTEX_PI_SIGNAL_FAIL", "wait");
    }

    pi_signal_contender_ok = 1;
    serial_puts("RBOS_L3_FUTEX_PI_SIGNAL_INTR\n");
    serial_flush();

    while (sched_ticks() < demo_deadline && pi_signal_phase != 2) {
        sched_yield();
    }
    if (pi_signal_phase != 2) {
        futex_test_halt("RBOS_L3_FUTEX_PI_OWNER_EXIT_FAIL", "phase");
    }

    pi_owner_exit_waiter_started = 1;
    serial_puts("RBOS_L3_FUTEX_PI_OWNER_EXIT_WAITER_START\n");
    serial_flush();

    result = futex_pi_lock(&pi_mutex, tid, 1, 1);
    if (result == FUTEX_OK) {
        futex_test_halt("RBOS_L3_FUTEX_PI_OWNER_EXIT_FAIL", "owner");
    }

    pi_owner_exit_waiter_ok = 1;
    serial_puts("RBOS_L3_FUTEX_PI_OWNER_EXIT_WAITER_OK\n");
    serial_flush();

    for (;;) {
        sched_yield();
    }
}

static void futex_stress_waiter_fiber(void *arg)
{
    (void)arg;

    for (uint32_t round = 1; round <= FUTEX_STRESS_ROUNDS; ++round) {
        int result;

        for (;;) {
            uint32_t zero = 0;

            if (copy_to_user((void *)(uintptr_t)futex_stress_word, &zero,
                             sizeof(zero)) != 0) {
                futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "word");
            }
            __atomic_store_n(&futex_stress_waiter_round, round,
                             __ATOMIC_RELEASE);
            result = futex_wait(futex_stress_word, 0,
                                FUTEX_BITSET_MATCH_ANY);
            if (result != -FUTEX_EAGAIN) {
                break;
            }
            if (sched_ticks() >= demo_deadline) {
                futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "retry");
            }
            sched_yield();
        }

        if (result != FUTEX_OK) {
            futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "wait");
        }
        __atomic_store_n(&futex_stress_waiter_done, round,
                         __ATOMIC_RELEASE);
    }

    futex_stress_waiter_ok = 1;
    serial_puts("RBOS_L3_FUTEX_CONCURRENT_WAITER_OK\n");
    serial_flush();

    for (;;) {
        sched_yield();
    }
}

static void futex_stress_waker_fiber(void *arg)
{
    (void)arg;

    for (uint32_t round = 1; round <= FUTEX_STRESS_ROUNDS; ++round) {
        uint32_t value = round;
        int woken = 0;

        while (sched_ticks() < demo_deadline &&
               __atomic_load_n(&futex_stress_waiter_round,
                               __ATOMIC_ACQUIRE) < round) {
            sched_yield();
        }
        if (__atomic_load_n(&futex_stress_waiter_round,
                            __ATOMIC_ACQUIRE) < round) {
            futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "ready");
        }

        if (copy_to_user((void *)(uintptr_t)futex_stress_word, &value,
                         sizeof(value)) != 0) {
            futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "word");
        }

        while (sched_ticks() < demo_deadline) {
            woken = futex_wake(futex_stress_word, 1,
                               FUTEX_BITSET_MATCH_ANY);
            if (woken == 1) {
                break;
            }
            sched_yield();
        }
        if (woken != 1) {
            futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "wake");
        }

        while (sched_ticks() < demo_deadline &&
               __atomic_load_n(&futex_stress_waiter_done,
                               __ATOMIC_ACQUIRE) < round) {
            sched_yield();
        }
        if (__atomic_load_n(&futex_stress_waiter_done,
                            __ATOMIC_ACQUIRE) < round) {
            futex_test_halt("RBOS_L3_FUTEX_CONCURRENT_FAIL", "done");
        }
    }

    futex_stress_waker_ok = 1;
    serial_puts("RBOS_L3_FUTEX_CONCURRENT_WAKER_OK\n");
    serial_flush();

    for (;;) {
        sched_yield();
    }
}

static void signal_lifecycle_child(void *arg)
{
    (void)arg;
    signal_lifecycle_child_pid = sched_current_pid();
    signal_lifecycle_child_started = 1;
}

static void signal_lifecycle_target(void *arg)
{
    struct signal_process *self;
    uint32_t pid = sched_current_pid();

    (void)arg;
    signal_lifecycle_target_pid = pid;
    self = signal_current();
    if (self != 0 && self->pid == (int)pid) {
        signal_lifecycle_current_ok = 1;
    }
    signal_lifecycle_target_started = 1;

    while (signal_lifecycle_target_release == 0) {
        sched_yield();
    }
}

static void signal_lifecycle_controller(void *arg)
{
    struct signal_process *self;
    uint64_t start;
    uint64_t pending = 0;
    uint32_t pid;
    uint32_t self_pid;
    int created = 0;
    int gone = 0;

    (void)arg;

    start = sched_ticks();
    while (signal_lifecycle_target_started == 0 &&
           sched_ticks() < start + 40) {
        sched_yield();
    }

    pid = signal_lifecycle_target_pid;
    self = signal_current();
    self_pid = sched_current_pid();
    if (self != 0 && self->pid == (int)self_pid && pid != 0 &&
        signal_process_lookup((int)pid) != 0) {
        created = 1;
    }

    signal_lifecycle_target_release = 1;

    start = sched_ticks();
    while (signal_process_lookup((int)pid) != 0 &&
           sched_ticks() < start + 40) {
        sched_yield();
    }
    gone = signal_process_lookup((int)pid) == 0;

    if (created && gone &&
        sched_spawn_on("sig_lifecycle_child", SCHED_PRIORITY_HIGH, 2,
                       signal_lifecycle_child, 0, 0) >= 0) {
        start = sched_ticks();
        while (signal_lifecycle_child_started == 0 &&
               sched_ticks() < start + 40) {
            sched_yield();
        }
        start = sched_ticks();
        while (signal_lifecycle_child_pid != 0 &&
               signal_process_lookup((int)signal_lifecycle_child_pid) != 0 &&
               sched_ticks() < start + 40) {
            sched_yield();
        }
        if (signal_pending_set((int)self_pid, &pending) == 0 &&
            (pending & (1ULL << SIGCHLD)) != 0) {
            signal_lifecycle_sigchld_ok = 1;
        }
    }

    if (created && gone && signal_lifecycle_current_ok != 0 &&
        signal_lifecycle_sigchld_ok != 0) {
        signal_lifecycle_controller_ok = 1;
        serial_puts("RBOS_L3_SIGNAL_TASK_LIFECYCLE_OK PID=");
        serial_write_hex((uint64_t)pid);
        serial_puts(" SIGCHLD=1\n");
    } else {
        serial_puts("RBOS_L3_SIGNAL_TASK_LIFECYCLE_FAIL CREATED=");
        serial_write_hex((uint64_t)created);
        serial_puts(" GONE=");
        serial_write_hex((uint64_t)gone);
        serial_puts(" CURRENT=");
        serial_write_hex((uint64_t)signal_lifecycle_current_ok);
        serial_puts(" SIGCHLD=");
        serial_write_hex((uint64_t)signal_lifecycle_sigchld_ok);
        serial_puts("\n");
    }
    serial_flush();
}


static void signal_delivery_handler(int sig)
{
    if (sig == SIGUSR1) {
        signal_delivery_handler_calls++;
    }
}

static void signal_delivery_target(void *arg)
{
    struct sigaction action;

    (void)arg;

    memset(&action, 0, sizeof(action));
    action.handler = signal_delivery_handler;
    (void)signal_sigaction((int)sched_current_pid(), SIGUSR1, &action, 0);

    signal_delivery_target_pid = sched_current_pid();
    signal_delivery_target_tid = sched_current_tid();
    signal_delivery_target_started = 1;

    while (signal_delivery_target_release == 0) {
        sched_yield();
    }

    sched_exit();
}

static void signal_delivery_controller(void *arg)
{
    uint64_t args[2];
    uint64_t start;
    uint32_t pid;
    uint32_t tid;
    int handler_ok = 0;
    int uid_ok = 0;

    (void)arg;

    start = sched_ticks();
    while (signal_delivery_target_started == 0 &&
           sched_ticks() < start + 60) {
        sched_yield();
    }

    pid = signal_delivery_target_pid;
    tid = signal_delivery_target_tid;
    if (pid != 0 && tid != 0) {
        args[0] = (uint64_t)pid;
        args[1] = (uint64_t)SIGUSR1;
        if (signal_syscall(SYS_KILL, args, 2) == 0) {
            start = sched_ticks();
            while (signal_delivery_handler_calls == 0 &&
                   sched_ticks() < start + 60) {
                sched_yield();
            }
            if (signal_delivery_handler_calls != 0) {
                handler_ok = 1;
            }
        }

        if (sched_set_uid(tid, 1) == 0 &&
            signal_syscall(SYS_KILL, args, 2) == -(int64_t)SIGNAL_EPERM) {
            uid_ok = 1;
        }
    }

    signal_delivery_target_release = 1;

    start = sched_ticks();
    while (pid != 0 && signal_process_lookup((int)pid) != 0 &&
           sched_ticks() < start + 60) {
        sched_yield();
    }

    signal_delivery_handler_ok = handler_ok;
    signal_delivery_uid_ok = uid_ok;
    if (handler_ok != 0 && uid_ok != 0 &&
        signal_process_lookup((int)pid) == 0) {
        signal_delivery_controller_ok = 1;
        serial_puts("RBOS_L3_SIGNAL_DELIVERY_OK HANDLER=1 UID_EPERM=1\n");
    } else {
        serial_puts("RBOS_L3_SIGNAL_DELIVERY_FAIL\n");
    }
    serial_flush();
}

static void demo_monitor(void *arg)
{
    const struct sched_stats *stats;
    uint64_t flags;
    int ok;

    (void)arg;

    while (sched_ticks() < demo_deadline) {
        __asm__ volatile("pause");
    }

    flags = sched_irq_save();
    stats = sched_get_stats();

    serial_puts("RBOS_L3_FIBER_COUNTS A=");
    serial_write_hex(fiber_counts[0]);
    serial_puts(" B=");
    serial_write_hex(fiber_counts[1]);
    serial_puts(" C=");
    serial_write_hex(fiber_counts[2]);
    serial_puts(" PREEMPTIONS=");
    serial_write_hex(stats->preemptions);
    serial_puts(" STEALS=");
    serial_write_hex(stats->steals);
    serial_puts(" SWITCHES=");
    serial_write_hex(stats->context_switches);
    serial_puts("\n");

    if (entropy_ready() != 0) {
        uint32_t readers = 0;
        uint32_t min_distinct = 0xFFFFFFFFu;
        int duplicate = 0;

        for (uint32_t left = 0; left < DEMO_FIBERS; ++left) {
            if (entropy_reader_bytes[left] != 0) {
                readers++;
                if (entropy_reader_distinct[left] < min_distinct) {
                    min_distinct = entropy_reader_distinct[left];
                }
            }
            for (uint32_t right = 0; right < left; ++right) {
                if (entropy_reader_bytes[left] != 0 &&
                    entropy_reader_bytes[right] != 0 &&
                    entropy_reader_checksums[left] ==
                        entropy_reader_checksums[right]) {
                    duplicate = 1;
                }
            }
        }

        if (readers == DEMO_FIBERS && duplicate == 0 && min_distinct >= 16u) {
            entropy_concurrency_ok = 1;
            serial_puts("RBOS_L4_ENTROPY_CONCURRENCY_OK READERS=");
            serial_write_hex(readers);
            serial_puts(" BYTES=");
            serial_write_hex(entropy_reader_bytes[0] +
                             entropy_reader_bytes[1] +
                             entropy_reader_bytes[2]);
            serial_puts(" DISTINCT=");
            serial_write_hex(min_distinct);
            serial_puts("\n");
        } else {
            serial_puts("RBOS_L4_ENTROPY_CONCURRENCY_FAIL READERS=");
            serial_write_hex(readers);
            serial_puts(" DUPLICATE=");
            serial_write_hex(duplicate != 0 ? 1u : 0u);
            serial_puts(" DISTINCT=");
            serial_write_hex(min_distinct == 0xFFFFFFFFu ? 0u : min_distinct);
            serial_puts("\n");
        }
    }

    ok = fiber_counts[0] > 0 && fiber_counts[1] > 0 && fiber_counts[2] > 0 &&
         stats->preemptions > 0 && stats->steals > 0 &&
         stats->context_switches > 0 && fault_victim_ran != 0 &&
         stats->exits > 0 && futex_waiter_ran != 0 &&
         futex_waiter_woken != 0 && futex_wake_ok != 0 &&
         futex_auth_ok != 0 && futex_signal_waiter_ran != 0 &&
         futex_signal_waiter_intr != 0 && futex_signal_kill_ok != 0 &&
         futex_alarm_waiter_started != 0 &&
         futex_alarm_waiter_intr != 0 &&
         futex_alarm_controller_ok != 0 &&
         robust_owner_exit_ok != 0 &&
         robust_waiter_ok != 0 && pi_owner_ok != 0 &&
         pi_auth_ok != 0 && pi_writefail_ok != 0 &&
         pi_contender_ok != 0 && futex_space_auth_ok != 0 &&
         pi_signal_owner_ok != 0 && pi_signal_contender_ok != 0 &&
         pi_owner_exit_waiter_ok != 0 && pi_owner_exit_ready != 0 &&
         futex_stress_waiter_ok != 0 && futex_stress_waker_ok != 0 &&
         signal_lifecycle_controller_ok != 0 &&
         signal_delivery_controller_ok != 0 &&
         (entropy_ready() == 0 || entropy_concurrency_ok != 0) &&
         pi_mutex.owner_tid == 0;

    if (futex_waiter_woken != 0 && futex_wake_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_FIBER_OK WAITER=1 WAKE=1\n");
    }
    if (futex_signal_waiter_intr != 0 && futex_signal_kill_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_SIGNAL_OK INTERRUPT=1 RECLAIM=1\n");
    }
    if (futex_alarm_waiter_intr != 0 && futex_alarm_controller_ok != 0) {
        serial_puts("RBOS_L3_SIGNAL_ALARM_FUTEX_OK WAKE=1\n");
    }
    if (robust_owner_exit_ok != 0 && robust_waiter_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_ROBUST_FIBER_OK OWNER_EXIT=1 WOKEN=1\n");
    }
    if (pi_owner_ok != 0 && pi_contender_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_FIBER_OK BOOST=1 HANDOFF=1\n");
    }
    if (futex_space_auth_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_SPACE_AUTH_OK FOREIGN=0\n");
    }
    if (pi_signal_owner_ok != 0 && pi_signal_contender_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_SIGNAL_OK INTERRUPT=1 RECLAIM=1\n");
    }
    if (pi_owner_exit_ready != 0 && pi_owner_exit_waiter_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_PI_OWNER_EXIT_OK WAITER=1\n");
    }
    if (futex_stress_waiter_ok != 0 && futex_stress_waker_ok != 0) {
        serial_puts("RBOS_L3_FUTEX_CONCURRENT_OK ROUNDS=");
        serial_write_hex(FUTEX_STRESS_ROUNDS);
        serial_puts("\n");
        serial_puts("RBOS_L3_FUTEX_SCHED_SCOPE=SINGLE\n");
    }

    if (ok) {
        serial_puts("RBOS_L3_PREEMPT_OK\n");
        serial_puts("RBOS_L3_BOOT_OK\n");
    } else {
        serial_puts("RBOS_L3_FAIL\n");
    }

    serial_flush();
    sched_irq_restore(flags);

    if (ok != 0) {
        userland_boot();
    }

    kernel_poweroff();

    for (;;) {
        __asm__ volatile("cli; hlt");
    }
}

int sched_selftest(void)
{
    struct cl_deque deque;
    struct mmap_space *space;
    volatile uint32_t *words;
    uint32_t zero = 0;
    int first = 11;
    int second = 22;
    int third = 33;
    void *stolen;
    void *popped;
    void *last;

    if (cl_init(&deque, 4) != 0) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL init\n");
        return -1;
    }

    if (cl_push(&deque, &first) != 0 || cl_push(&deque, &second) != 0 ||
        cl_push(&deque, &third) != 0) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL push\n");
        return -1;
    }

    if (cl_size(&deque) != 3) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL size\n");
        return -1;
    }

    stolen = cl_steal(&deque);
    if (stolen != &first) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL fifo\n");
        return -1;
    }

    popped = cl_pop(&deque);
    if (popped != &third) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL lifo\n");
        return -1;
    }

    last = cl_steal(&deque);
    if (last != &second) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL tail\n");
        return -1;
    }

    if (cl_steal(&deque) != 0 || cl_empty(&deque) == 0) {
        serial_puts("RBOS_L3_CHASE_LEV_FAIL empty\n");
        return -1;
    }

    serial_puts("RBOS_L3_CHASE_LEV_OK STEALS=");
    serial_write_hex(deque.steal_success);
    serial_puts(" POPS=");
    serial_write_hex(deque.pop_ops);
    serial_puts("\n");

    space = mmap_space_create();
    if (space == 0 || mmap_set_current_space(space) != 0) {
        serial_puts("RBOS_L3_FUTEX_FIBER_FAIL space\n");
        return -1;
    }

    words = (volatile uint32_t *)mmap_anon(
        space, MMAP_PAGE_SIZE,
        MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
            MMAP_MAP_PRIVATE);
    if (words == 0) {
        serial_puts("RBOS_L3_FUTEX_FIBER_FAIL map\n");
        return -1;
    }

    futex_word = &words[0];
    pi_word = &words[8];
    robust_futex_word = &words[12];
    futex_signal_word = &words[16];
    futex_space_auth_word = &words[20];
    futex_stress_word = &words[24];
    futex_alarm_word = &words[28];
    if (copy_to_user((void *)(uintptr_t)futex_word, &zero,
                     sizeof(zero)) != 0 ||
        copy_to_user((void *)(uintptr_t)pi_word, &zero,
                     sizeof(zero)) != 0 ||
        copy_to_user((void *)(uintptr_t)robust_futex_word, &zero,
                     sizeof(zero)) != 0 ||
        copy_to_user((void *)(uintptr_t)futex_signal_word, &zero,
                     sizeof(zero)) != 0 ||
        copy_to_user((void *)(uintptr_t)futex_space_auth_word, &zero,
                     sizeof(zero)) != 0 ||
        copy_to_user((void *)(uintptr_t)futex_stress_word, &zero,
                     sizeof(zero)) != 0 ||
        copy_to_user((void *)(uintptr_t)futex_alarm_word, &zero,
                     sizeof(zero)) != 0) {
        serial_puts("RBOS_L3_FUTEX_FIBER_FAIL init\n");
        return -1;
    }

    return 0;
}

void sched_demo_start(void)
{
    if (sched_init() != 0) {
        serial_puts("RBOS_L3_SCHED_INIT_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    serial_puts("RBOS_L3_TCB_INIT_OK\n");
    serial_puts("RBOS_L3_PIT_OK\n");

    if (sched_selftest() != 0) {
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    demo_deadline = DEMO_TICKS;

    for (uint32_t index = 0; index < DEMO_FIBERS; ++index) {
        if (sched_spawn_on("fiber", SCHED_PRIORITY_NORMAL, 2, demo_fiber,
                           (void *)(uintptr_t)index, 0) < 0) {
            serial_puts("RBOS_L3_SPAWN_FAIL\n");
            serial_flush();
            kernel_poweroff();
            for (;;) {
                __asm__ volatile("cli; hlt");
            }
        }
    }

    if (sched_spawn_on("fault_victim", SCHED_PRIORITY_NORMAL, 2, fault_victim,
                       0, 2) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_waiter", SCHED_PRIORITY_HIGH, 2,
                       futex_waiter_fiber, 0, 0) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_waker", SCHED_PRIORITY_NORMAL, 2,
                       futex_waker_fiber, 0, 0) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_signal_waiter", SCHED_PRIORITY_HIGH, 2,
                       futex_signal_waiter_fiber, 0, 0) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_signal_killer", SCHED_PRIORITY_NORMAL, 2,
                       futex_signal_killer_fiber, 0, 1) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_alarm_waiter", SCHED_PRIORITY_HIGH, 2,
                       futex_alarm_waiter_fiber, 0, 0) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_alarm_controller", SCHED_PRIORITY_NORMAL, 2,
                       futex_alarm_controller_fiber, 0, 1) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("robust_owner", SCHED_PRIORITY_NORMAL, 2,
                       robust_owner_fiber, 0, 1) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("robust_waiter", SCHED_PRIORITY_HIGH, 2,
                       robust_waiter_fiber, 0, 2) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("pi_owner", SCHED_PRIORITY_NORMAL, 2,
                       pi_owner_fiber, 0, 1) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("pi_contender", SCHED_PRIORITY_NORMAL, 2,
                       pi_contender_fiber, 0, 2) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_stress_waiter", SCHED_PRIORITY_NORMAL, 2,
                       futex_stress_waiter_fiber, 0, 0) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("futex_stress_waker", SCHED_PRIORITY_NORMAL, 2,
                       futex_stress_waker_fiber, 0, 1) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("sig_lifecycle_target", SCHED_PRIORITY_HIGH, 2,
                       signal_lifecycle_target, 0, 2) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("sig_lifecycle_controller", SCHED_PRIORITY_HIGH, 2,
                       signal_lifecycle_controller, 0, 3) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("sig_delivery_target", SCHED_PRIORITY_HIGH, 2,
                       signal_delivery_target, 0, 0) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("sig_delivery_controller", SCHED_PRIORITY_HIGH, 2,
                       signal_delivery_controller, 0, 3) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    if (sched_spawn_on("monitor", SCHED_PRIORITY_NORMAL, 2, demo_monitor, 0, 1) < 0) {
        serial_puts("RBOS_L3_SPAWN_FAIL\n");
        serial_flush();
        kernel_poweroff();
        for (;;) {
            __asm__ volatile("cli; hlt");
        }
    }

    serial_puts("RBOS_L3_FIBERS_READY\n");
    serial_flush();

    sched_start();
}
