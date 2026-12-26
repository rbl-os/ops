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
timeout 40 qemu-system-x86_64 -cpu max -cdrom rbos.iso -serial stdio -display none -no-reboot >"$LOG" 2>&1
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

require_marker 'RBOS_L2_VMGUARD_MPROTECT_OK' 'mprotect read-only/guard page transition failed'
require_marker 'RBOS_L2_VMGUARD_GUARD_OK' 'PROT_NONE guard page fault/rejection failed'
require_marker 'RBOS_L2_VMGUARD_STACK_GROW_OK' 'stack-growth demand faults failed'
require_marker 'RBOS_L2_VMGUARD_STACK_GUARD_OK' 'stack guard/overflow faults failed'
require_marker 'RBOS_L2_VMGUARD_COPY_OK' 'copy_to_user/copy_from_user validation failed'
require_marker 'RBOS_L2_VMGUARD_COW_MPROTECT_OK' 'COW-shared mprotect isolation failed'
require_marker 'RBOS_L2_VMGUARD_FORK_PROTNONE_OK' 'fork of PROT_NONE page lost frame contents'
require_marker 'RBOS_L2_VMGUARD_WRITEONLY_OK' 'write-only demand mapping failed'
require_marker 'RBOS_L2_VMGUARD_EXECONLY_OK' 'exec-only demand mapping failed'
require_marker 'RBOS_L2_VMGUARD_MPROTECT_PARTIAL_OK' 'partial mprotect range hardening failed'
require_marker 'RBOS_L2_VMGUARD_SMAP_TEST_OK ACTIVE=1' 'SMAP-safe user copy path was not verified'
require_marker 'RBOS_L2_VMGUARD_SMAP_LIFETIME_OK CR4_SMAP=1' 'SMAP was not left enabled for the running kernel'
require_marker 'RBOS_L6_VMGUARD_SMAP_LIFETIME_OK CR4_SMAP=1' 'SMAP did not remain enabled after userland boot'
require_marker 'RBOS_L2_VMGUARD_SELFTEST_OK' 'vm-guard self-test summary marker missing'
require_marker 'RBOS_L2_VMGUARD_BOOT_OK' 'vm-guard boot marker missing'
require_marker 'RBOS_L2_BOOT_OK' 'Layer 2 boot marker missing'

if grep -q 'RBOS_L2_VMGUARD_FAIL' "$LOG"; then
    echo "[FAIL] vm-guard self-test reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if grep -q 'RBOS_L2_MMAP_FAIL' "$LOG"; then
    echo "[FAIL] mmap self-test reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] vm-guard-pages: mprotect guard pages, SMAP-safe copy_to/from_user and stack-growth faults verified in headless QEMU"
