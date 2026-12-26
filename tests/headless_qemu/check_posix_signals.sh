#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

# Force a full rebuild so a stale tracked object/ISO can never satisfy the
# marker assertions without compiling the reviewed sources.
make -B iso

LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

set +e
timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot >"$LOG" 2>&1
QEMU_RC=$?
set -e

require_marker() {
    local marker="$1"
    local description="$2"
    if ! grep -qF "$marker" "$LOG"; then
        echo "[FAIL] $description ($marker missing)" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

forbid_marker() {
    local marker="$1"
    local description="$2"
    if grep -qF "$marker" "$LOG"; then
        echo "[FAIL] $description ($marker present)" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

require_marker 'RBOS_L3_SIGNAL_INIT_OK' 'POSIX signal subsystem did not initialize'
require_marker 'RBOS_L3_SIGNAL_MASK_OK' 'pending/blocked signal masks were not tracked'
require_marker 'RBOS_L3_SIGNAL_UNBLOCK_OK' 'unblocking a pending signal failed'
require_marker 'RBOS_L3_SIGNAL_HANDLER_OK' 'signal handler was not invoked with the delivered signo'
require_marker 'RBOS_L3_SIGNAL_SIGRETURN_OK' 'sigreturn did not restore the saved register context and mask'
require_marker 'RBOS_L3_SIGNAL_DEFAULT_OK' 'default signal actions did not terminate the target process'
require_marker 'RBOS_L3_SIGNAL_KILL_OK' 'kill syscall did not queue a signal for another process'
require_marker 'RBOS_L3_SIGNAL_RAISE_OK' 'raise syscall did not deliver to the current process'
require_marker 'RBOS_L3_SIGNAL_JOB_OK' 'SIGSTOP/SIGCONT job-control transitions failed'
require_marker 'RBOS_L3_SIGNAL_NODEFER_OK' 'SA_NODEFER handler masking failed'
require_marker 'RBOS_L3_SIGNAL_ALARM_OK' 'timer-backed SIGALRM delivery failed'
require_marker 'RBOS_L3_SIGNAL_ALARM_SYSCALL_OK' 'SYS_ALARM did not return previous remaining/cancel/overflow correctly'
require_marker 'RBOS_L3_SIGNAL_ALARM_FUTEX_OK' 'SIGALRM did not interrupt a futex-blocked target'
require_marker 'RBOS_L3_SIGNAL_SYSCALL_OK' 'signal syscall surface did not match the kernel API'
require_marker 'RBOS_L3_SIGNAL_AUTH_OK' 'signal syscall authorization (self/EPERM/privilege) failed'
require_marker 'RBOS_L3_SIGNAL_LIMITS_OK' 'signal syscall null/overflow/EFAULT hardening failed'
require_marker 'RBOS_L3_SIGNAL_EFAULT_ATOMIC_OK' 'EFAULT after a valid action/mask still mutated signal state'
require_marker 'RBOS_L3_SIGNAL_SIGINFO_OK' 'SA_SIGINFO 3-argument handler ABI failed'
require_marker 'RBOS_L3_SIGNAL_REAL_CONTEXT_OK' 'real register context capture/restore or user-handler execution failed'
require_marker 'RBOS_L3_SIGNAL_HANDLER_SPACE_OK' 'handler validation was not bound to the caller address space'
require_marker 'RBOS_L3_SIGNAL_HANDLER_VALIDATION_OK' 'sigaction user/kernel handler validation or old-action immutability failed'
require_marker 'RBOS_L3_SIGNAL_ALARM_EDGE_OK' 'SIGALRM cancel/overflow/kill-stat edge cases failed'
require_marker 'RBOS_L3_SIGNAL_DISPATCH_LIFECYCLE_OK' 'signal handler dispatch/destroy lifecycle race handling failed'
require_marker 'RBOS_L3_SIGNAL_DELIVERY_OK' 'scheduler-backed signal delivery or uid kill authorization failed'
require_marker 'RBOS_L3_SIGNAL_LASTERROR_OK' 'last_error was not cleared on success or set on failure'
require_marker 'RBOS_L3_SIGNAL_TASK_LIFECYCLE_OK' 'signal state was not tied to real spawned task lifecycle'
require_marker 'RBOS_L3_SIGNAL_SELFTEST_OK' 'POSIX signal self-test summary marker missing'
require_marker 'RBOS_L3_SIGNAL_BOOT_OK' 'POSIX signal boot marker missing'
require_marker 'RBOS_L3_BOOT_OK' 'Layer 3 scheduler boot marker missing'

forbid_marker 'RBOS_L3_SIGNAL_FAIL' 'POSIX signal self-test reported a failure'
forbid_marker 'RBOS_L3_SIGNAL_INIT_FAIL' 'POSIX signal subsystem failed to initialize'
forbid_marker 'RBOS_L3_SIGNAL_SELFTEST_FAIL' 'POSIX signal self-test aborted'
forbid_marker 'RBOS_L3_SIGNAL_TASK_LIFECYCLE_FAIL' 'signal task lifecycle integration failed'
forbid_marker 'RBOS_L3_SIGNAL_DELIVERY_FAIL' 'scheduler-backed signal delivery or uid kill authorization failed'

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] posix-signals: masks, real-context user-handler sigreturn, SA_SIGINFO, job control, SA_NODEFER, SIGALRM futex interruption, per-space handler validation, atomic EFAULT behavior, self/EPERM/privilege syscall authorization, null/overflow/EFAULT hardening and real-task signal lifecycle verified in headless QEMU"
