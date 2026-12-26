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

require_marker 'RBOS_L4_ELF_PARSE_OK' 'ELF64 header/program header parsing failed'
require_marker 'RBOS_L4_ELF_REJECT_OK COUNT=38' 'malformed-image rejection count mismatch'
require_marker 'RBOS_L4_ELF_LOAD_REJECT_OK' 'defensive PT_LOAD range validation failed'
require_marker 'RBOS_L4_ELF_EXECVE_ERROR_OK' 'ELF64 execve error paths failed'
require_marker 'RBOS_L4_ELF_STACK_EDGE_OK' 'ELF64 argv/envp stack edge cases failed'
require_marker 'RBOS_L4_ELF_PERM_OK' 'ELF64 segment permission enforcement failed'
require_marker 'RBOS_L4_ELF_LOW_BASE_OK' 'ELF64 high-VA base handling failed'
require_marker 'RBOS_L4_ELF_BSS_BOUNDS_OK' 'ELF64 BSS-only/file-boundary acceptance failed'
require_marker 'RBOS_L4_ELF_NULL_API_OK' 'ELF64 public API NULL handling failed'
require_marker 'RBOS_L4_ELF_UNLOAD_FORGE_OK' 'ELF64 forged-descriptor unload guard failed'
require_marker 'RBOS_L4_ELF_STACK_EXEC_EDGE_OK' 'ELF64 near-boundary stack execution failed'
require_marker 'RBOS_L4_ELF_LOAD_OK' 'ELF64 PT_LOAD segment mapping failed'
require_marker 'RBOS_L4_ELF_PAYLOAD_OK' 'loaded ELF64 payload did not execute'
require_marker 'RBOS_L4_ELF_EXEC_OK' 'ELF64 entry point returned an unexpected status'
require_marker 'RBOS_L4_ELF_OK' 'ELF64 loader self-test marker missing'
require_marker 'RBOS_L6_ELF_EXECVE_OK' 'ELF64 execve path did not load the image'
require_marker 'RBOS_L6_ELF_STACK_OK' 'ELF64 argv/envp stack was not constructed'
require_marker 'RBOS_L6_ELF_ARGV_OK ARGC=3' 'ELF64 payload did not observe argv'
require_marker 'RBOS_L6_ELF_ENVP_OK ENVC=3' 'ELF64 payload did not observe envp'
require_marker 'RBOS_L6_ELF_EXEC_OK' 'ELF64 exec entry point did not return cleanly'
require_marker 'RBOS_L6_BOOT_OK' 'Layer 6 boot marker missing'

if grep -qE 'RBOS_L4_ELF_.*FAIL' "$LOG"; then
    echo "[FAIL] ELF64 loader reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] elf-loader: malformed-image rejection, canonical address validation, W^X segment permissions, argv/envp stack edges, execve error paths and page reclaim verified in headless QEMU"
