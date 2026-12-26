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

require_marker 'RBOS_L2_MEMMAP_OK' 'hardware memory map was not parsed'
require_marker 'RBOS_L2_FRAME_ALLOC_OK' 'physical frame allocation did not succeed'
require_marker 'RBOS_L2_FRAME_REUSE_OK' 'freed physical frame was not reused'
require_marker 'RBOS_L2_PAGE_MAP_OK' '4KB virtual page was not mapped'
require_marker 'RBOS_L2_PAGE_UNMAP_OK' '4KB virtual page was not unmapped'
require_marker 'RBOS_L2_HEAP_OK' 'kernel heap allocation did not succeed'
require_marker 'RBOS_L2_ARENA_OK' 'per-fiber arenas were not independent'
require_marker 'RBOS_L2_ARENA_REUSE_OK' 'per-fiber arena did not reuse its base'
require_marker 'RBOS_L2_BOOT_OK' 'Layer 2 boot marker missing'

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] mem-paging: memory map, frame bitmap, 4KB map/unmap, heap and arena reuse verified in headless QEMU"
