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

require_marker 'RBOS_L2_MMAP_INIT_OK' 'demand mmap subsystem did not initialize'
require_marker 'RBOS_L2_MMAP_DEMAND_OK' 'anonymous pages were not faulted in on demand'
require_marker 'RBOS_L2_MMAP_DEMAND_ZERO_OK' 'demand-faulted pages were not fully zero-filled'
require_marker 'RBOS_L2_MMAP_USER_OK' 'mmap pages were not mapped as user-accessible'
require_marker 'RBOS_L2_MMAP_USER_FAULT_OK' 'ring-3 demand fault was not serviced'
require_marker 'RBOS_L2_MMAP_COW_OK' 'copy-on-write fork did not isolate parent and child'
require_marker 'RBOS_L2_MMAP_SWAP_OK' 'swap-backed reclaim did not evict and restore the page'
require_marker 'RBOS_L2_MMAP_UNMAP_OK' 'mmap unmap validation/partial unmap failed'
require_marker 'RBOS_L2_MMAP_EDGE_OK' 'mmap boundary/error handling failed'
require_marker 'RBOS_L2_MMAP_EXHAUST_OK' 'swap/frame exhaustion handling failed'
require_marker 'RBOS_L2_MMAP_RECOVERY_OK' 'COW/fork rollback after failure was not recoverable'
require_marker 'RBOS_L2_MMAP_CAPACITY_OK' 'resource capacity or virtual range reuse failed'
require_marker 'RBOS_L2_MMAP_RESOURCE_OK' 'space/area exhaustion or retired-hole reuse failed'
require_marker 'RBOS_L2_MMAP_PROT_OK' 'read-only/execute/NX protection semantics failed'
require_marker 'RBOS_L2_MMAP_INJECT_OK' 'demand/swap/fork mapping-failure recovery failed'
require_marker 'RBOS_L2_MMAP_LIFECYCLE_OK' 'swapped/COW-shared page lifecycle failed'
require_marker 'RBOS_L2_MMAP_BINDING_OK' 'faulting-space binding failed'
require_marker 'RBOS_L2_MMAP_USER_FAULT_RECOVER_OK' 'ring-3 page fault was not recovered'
require_marker 'RBOS_L2_MMAP_MALFORMED_OK' 'malformed/reserved page-fault error codes were not rejected'
require_marker 'RBOS_L2_MMAP_FORK_TREE_OK' 'fork tree isolation failed'
require_marker 'RBOS_L2_MMAP_MIXED_FORK_OK' 'mixed swapped/COW fork isolation failed'
require_marker 'RBOS_L2_MMAP_SWAP_FULL_OK' 'fork under swap exhaustion failed'
require_marker 'RBOS_L2_MMAP_REAL_OOM_OK' 'real frame exhaustion rollback/reclaim failed'
require_marker 'RBOS_L2_MMAP_OOM_OK' 'OOM reclaim path was not exercised'
require_marker 'RBOS_L2_MMAP_API_OK' 'public mmap API validation failed'
require_marker 'RBOS_L2_MMAP_INVARIANTS_OK' 'mmap live-page invariants failed'
require_marker 'RBOS_L2_MMAP_SELFTEST_OK' 'mmap self-test summary marker missing'
require_marker 'RBOS_L2_MMAP_BOOT_OK' 'mmap demand boot marker missing'
require_marker 'RBOS_L2_BOOT_OK' 'Layer 2 boot marker missing'

if grep -q 'RBOS_L2_MMAP_FAIL' "$LOG"; then
    echo "[FAIL] mmap demand self-test reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] mmap-demand: anonymous demand paging, COW fork isolation and swap-backed reclaim verified in headless QEMU"
