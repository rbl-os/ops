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

if ! grep -q 'RBOS_L1_SERIAL_OK' "$LOG"; then
    echo "[FAIL] COM1 serial console did not initialize" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -q 'RBOS_L1_GDT_OK' "$LOG"; then
    echo "[FAIL] GDT load marker missing" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -q 'RBOS_L1_IDT_OK' "$LOG" || ! grep -q 'RBOS_L1_IDT_RETURN_OK' "$LOG"; then
    echo "[FAIL] IDT breakpoint round-trip markers missing" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -q 'RBOS_L1_BOOT_OK' "$LOG"; then
    echo "[FAIL] RBOS_L1_BOOT_OK marker missing" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] boot-idt: Multiboot2 entry, GDT, IDT and COM1 serial verified in headless QEMU"
