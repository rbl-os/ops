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

require_marker 'RBOS_L1_GDT_DESCRIPTORS_OK' 'GDT descriptors were not populated correctly'
require_marker 'RBOS_L1_TSS_LOADED_OK SELECTOR=28' 'TSS selector was not loaded into the task register'
require_marker 'RBOS_L1_GDT_RING3_OK CS=23 SS=1b' 'ring 3 GDT selectors were not exercised through the TSS'
require_marker 'RBOS_L1_GDT_TSS_OK' 'GDT/TSS self-test marker missing'

for bad in 'RBOS_L1_GDT_DESCRIPTOR_FAIL' 'RBOS_L1_GDT_RING3_FAIL' 'RBOS_L1_GDT_SELFTEST_FAIL'; do
    if grep -q "$bad" "$LOG"; then
        echo "[FAIL] GDT/TSS self-test reported $bad" >&2
        cat "$LOG" >&2
        exit 1
    fi
done

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] gdt-tss: GDT descriptors, TSS RSP0 and a ring 3 interrupt round-trip verified in headless QEMU"
