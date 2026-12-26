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
timeout 30 qemu-system-x86_64 -cdrom rbos.iso -machine pc,acpi=off \
    -serial stdio -display none -no-reboot >"$LOG" 2>&1
QEMU_RC=$?
set -e

check_marker() {
    if ! grep -qF "$1" "$LOG"; then
        echo "[FAIL] $2" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

check_marker 'RBOS_L4_ACPI_ABSENT' 'ACPI absent path was not reached with acpi=off'
check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot did not complete with ACPI absent'
check_marker 'RBOS_L6_BOOT_OK' 'Layer 6 boot did not complete with ACPI absent'

if [ "$QEMU_RC" -eq 124 ]; then
    echo "[FAIL] ACPI-absent fallback hung instead of resetting/powering off" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] ACPI-absent fallback exited with status $QEMU_RC" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] acpi-power: absent ACPI fallback reset/poweroff terminated headless QEMU"
