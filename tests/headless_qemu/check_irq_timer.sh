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

forbid_marker() {
    local marker="$1"
    local description="$2"
    if grep -q "$marker" "$LOG"; then
        echo "[FAIL] $description ($marker present)" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

require_marker 'RBOS_L1_IRQ_PIC_REMAP_OK' 'PIC vectors were not remapped to 0x20/0x28'
require_marker 'RBOS_L1_IRQ_PIT_OK' 'PIT channel 0 was not programmed'
require_marker 'RBOS_L1_IRQ_PIC_OK' 'periodic PIT IRQs did not reach the IDT'
require_marker 'RBOS_L1_IRQ_APIC_OK' 'local APIC was not initialized'
require_marker 'RBOS_L1_IRQ_IOAPIC_OK' 'IOAPIC redirection entry was not routable'
require_marker 'RBOS_L1_IRQ_APIC_TIMER_OK' 'local APIC timer did not deliver an interrupt'
require_marker 'RBOS_L1_IRQ_TIMER_OK' 'IRQ/timer integration marker missing'
require_marker 'RBOS_L1_BOOT_OK' 'Layer 1 boot marker missing'
require_marker 'RBOS_L3_BOOT_OK' 'Layer 3 boot marker missing'
forbid_marker 'RBOS_L1_IRQ_TIMER_FAIL' 'IRQ/timer self-test reported a failure'

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] irq-timer: PIC remap/EOI, PIT periodic IRQ delivery, IOAPIC routing and local APIC timer verified in headless QEMU"
