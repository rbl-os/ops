#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

make iso

LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

set +e
timeout 30 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot >"$LOG" 2>&1
QEMU_RC=$?
set -e

require_marker() {
    local marker="$1"
    local description="$2"
    if ! grep -q "$marker" "$LOG"; then
        echo "[FAIL] $description ($marker missing)" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

require_marker 'RBOS_L3_TCB_INIT_OK' 'task control block table was not initialized'
require_marker 'RBOS_L3_PIT_OK' 'PIT timer was not programmed'
require_marker 'RBOS_L3_CHASE_LEV_OK' 'Chase-Lev work-stealing deque self-test failed'
require_marker 'RBOS_L3_FIBERS_READY' 'fibers were not created'
require_marker 'RBOS_L3_FAULT_VICTIM_START' 'user-fault victim task did not run'
require_marker 'RBOS_L3_USER_FAULT_TERMINATED' 'user page fault did not terminate the victim task'
require_marker 'RBOS_L3_PREEMPT_OK' 'preemptive fiber interleaving did not occur'
require_marker 'RBOS_L3_BOOT_OK' 'Layer 3 boot marker missing'

for fiber in A B C; do
    COUNT=$(grep -c "RBOS_L3_FIBER_${fiber} " "$LOG" || true)
    if [ "$COUNT" -lt 2 ]; then
        echo "[FAIL] fiber ${fiber} ran fewer than two timer slices (count=$COUNT)" >&2
        cat "$LOG" >&2
        exit 1
    fi
done

TRANSITIONS=$(grep -o 'RBOS_L3_FIBER_[ABC]' "$LOG" | awk 'NR == 1 { prev = $0; next } $0 != prev { count++; prev = $0 } END { print count + 0 }')
if [ "$TRANSITIONS" -lt 2 ]; then
    echo "[FAIL] serial output does not show fiber interleaving (transitions=$TRANSITIONS)" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] sched-fibers: TCB, PIT preemption, register context switching and Chase-Lev work stealing verified in headless QEMU (transitions=$TRANSITIONS)"
