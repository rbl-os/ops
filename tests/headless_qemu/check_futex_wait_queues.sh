#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

rm -f build/kernel/boot/kernel.o build/kernel/sched/futex.o \
    build/kernel/sched/futex_selftest.o build/kernel/sched/sched.o \
    build/kernel/sched/sched_selftest.o
make iso

LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

set +e
timeout 90 qemu-system-x86_64 -smp 2 -cdrom rbos.iso -serial stdio \
    -display none -no-reboot >"$LOG" 2>&1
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

require_marker 'RBOS_L1_SMP_BOOT_OK CPUS=2 ONLINE=2' 'two CPUs were not online under -smp 2'
require_marker 'RBOS_L3_FUTEX_INIT_OK' 'futex hash table did not initialize'
require_marker 'RBOS_L3_FUTEX_HASH_OK' 'futex address hash buckets were not usable'
require_marker 'RBOS_L3_FUTEX_WAIT_WAKE_OK' 'futex wait/wake hash queue collision isolation or bitset filtering failed'
require_marker 'RBOS_L3_FUTEX_POOL_OK' 'futex waiter pool exhaustion handling failed'
require_marker 'RBOS_L3_FUTEX_ORDER_OK' 'futex wait/wake queue did not preserve FIFO wake order'
require_marker 'RBOS_L3_FUTEX_SPACE_OK' 'futex identity was not isolated per real address space'
require_marker 'RBOS_L3_FUTEX_ROBUST_OK' 'robust futex cleanup did not validate ownership, enforce ranges or wake waiters'
require_marker 'RBOS_L3_FUTEX_PI_OK' 'priority-inheriting mutex trylock left phantom waiters'
require_marker 'RBOS_L3_FUTEX_SELFTEST_OK' 'futex self-test summary marker missing'
require_marker 'RBOS_L3_FUTEX_SCHED_SCOPE=SINGLE' 'futex concurrency scope was not declared as single-scheduler'
require_marker 'RBOS_L3_FUTEX_BOOT_OK' 'futex boot marker missing'
require_marker 'RBOS_L3_FUTEX_SPACE_AUTH_OK FOREIGN=0' 'futex caller-supplied space id was not authorized'
require_marker 'RBOS_L3_FUTEX_CONCURRENT_OK' 'concurrent futex wait/wake stress did not complete'
require_marker 'RBOS_L3_FUTEX_PI_SIGNAL_OK' 'priority-inheriting futex waiter was not interrupted on signal'
require_marker 'RBOS_L3_FUTEX_PI_OWNER_EXIT_OK' 'priority-inheriting futex waiter was not reclaimed on owner exit'
require_marker 'RBOS_L3_FUTEX_WAITER_START' 'blocking futex waiter fiber did not start'
require_marker 'RBOS_L3_FUTEX_WAITER_WOKEN' 'blocking futex waiter fiber was not woken'
require_marker 'RBOS_L3_FUTEX_WAKE_OK' 'futex wake fiber did not wake the blocked waiter'
require_marker 'RBOS_L3_FUTEX_AUTH_OK' 'robust futex pid authentication failed to reject a foreign pid'
require_marker 'RBOS_L3_FUTEX_SIGNAL_WAITER_START' 'signal-interruptible futex waiter fiber did not start'
require_marker 'RBOS_L3_FUTEX_SIGNAL_WAITER_INTR' 'futex waiter was not interrupted with EINTR on SIGTERM'
require_marker 'RBOS_L3_FUTEX_SIGNAL_KILL_OK' 'signal path did not reclaim the blocked futex waiter'
require_marker 'RBOS_L3_FUTEX_SIGNAL_OK' 'signal-driven futex reclaim path marker missing'
require_marker 'RBOS_L3_FUTEX_ROBUST_WAITER_START' 'robust futex waiter fiber did not start'
require_marker 'RBOS_L3_FUTEX_ROBUST_WAITER_WOKEN' 'robust futex waiter was not woken by owner task exit'
require_marker 'RBOS_L3_FUTEX_ROBUST_FIBER_OK' 'robust futex owner exit did not wake a genuinely blocked waiter'
require_marker 'RBOS_L3_FUTEX_PI_AUTH_OK' 'priority-inheriting mutex accepted a foreign tid'
require_marker 'RBOS_L3_FUTEX_PI_WRITEFAIL_OK' 'priority-inheriting unlock ignored a failed user-word write'
require_marker 'RBOS_L3_FUTEX_FIBER_OK' 'futex fiber wait/wake integration marker missing'
require_marker 'RBOS_L3_FUTEX_PI_FIBER_OK' 'priority-inheriting mutex boost or blocking handoff failed'
require_marker 'RBOS_L3_BOOT_OK' 'Layer 3 scheduler boot marker missing'

forbid_marker 'RBOS_L3_FUTEX_FAIL' 'futex self-test reported a failure'
forbid_marker 'RBOS_L3_FUTEX_SELFTEST_FAIL' 'futex self-test aborted'
forbid_marker 'RBOS_L3_FUTEX_WAITER_FAIL' 'blocking futex waiter returned an error'
forbid_marker 'RBOS_L3_FUTEX_WAKE_FAIL' 'futex wake fiber failed to wake the waiter'
forbid_marker 'RBOS_L3_FUTEX_AUTH_FAIL' 'robust futex pid authentication accepted a foreign pid'
forbid_marker 'RBOS_L3_FUTEX_SIGNAL_WAITER_FAIL' 'signal-interruptible futex waiter did not return EINTR'
forbid_marker 'RBOS_L3_FUTEX_SIGNAL_KILL_FAIL' 'signal path failed to reclaim the blocked futex waiter'
forbid_marker 'RBOS_L3_FUTEX_ROBUST_WAITER_FAIL' 'robust futex waiter failed before or during owner exit'
forbid_marker 'RBOS_L3_FUTEX_ROBUST_OWNER_FAIL' 'robust futex owner failed to set up or find a blocked waiter'
forbid_marker 'RBOS_L3_FUTEX_PI_AUTH_FAIL' 'priority-inheriting mutex accepted a foreign tid'
forbid_marker 'RBOS_L3_FUTEX_PI_FIBER_FAIL' 'priority-inheriting mutex fiber self-test failed'
forbid_marker 'RBOS_L3_FUTEX_SPACE_AUTH_FAIL' 'futex accepted a caller-supplied foreign space id'
forbid_marker 'RBOS_L3_FUTEX_CONCURRENT_FAIL' 'concurrent futex wait/wake stress failed'
forbid_marker 'RBOS_L3_FUTEX_PI_SIGNAL_FAIL' 'priority-inheriting futex signal reclaim failed'
forbid_marker 'RBOS_L3_FUTEX_PI_OWNER_EXIT_FAIL' 'priority-inheriting futex owner-exit reclaim failed'
forbid_marker 'RBOS_L3_FAIL' 'Layer 3 scheduler reported a failure'

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] futex-wait-queues: hash wait/wake queues, bitset filtering, real address-space isolation, caller-space authorization, waiter-pool exhaustion, signal-driven EINTR reclaim, robust owner-died cleanup, priority-inheriting mutex boost/handoff plus PI signal/owner-exit reclaim, blocking fiber wake and a real concurrent wait/wake stress verified in headless QEMU -smp 2 (futex concurrency explicitly scoped to the single scheduler; SMP boot verified separately)"
