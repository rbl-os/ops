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

require_marker 'RBOS_L6_DYN_RELOC_PARSE_OK' 'ELF64 PT_DYNAMIC relocation metadata was not parsed'
require_marker 'RBOS_L6_DYN_SHARED_LOAD_OK' 'DT_NEEDED shared library was not loaded'
require_marker 'RBOS_L6_DYN_LAZY_PENDING_OK' 'lazy PLT slot was resolved eagerly'
require_marker 'RBOS_L6_DYN_RELOC_OK' 'ELF64 dynamic relocations were not applied'
require_marker 'RBOS_L6_DYN_LAZY_BIND_OK' 'lazy PLT binding did not resolve the shared symbol'
require_marker 'RBOS_L6_DYN_LINKER_OK' 'dynamic linker self-test marker missing'
require_marker 'RBOS_L6_BOOT_OK' 'Layer 6 boot marker missing'

if grep -q 'RBOS_L6_DYN_LINKER_FAIL' "$LOG"; then
    echo "[FAIL] dynamic linker reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] dyn-linker: ELF64 PT_DYNAMIC parsing, DT_NEEDED shared-library load, relocation and lazy PLT binding verified in headless QEMU"
