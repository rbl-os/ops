#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

make iso

DISK="$(mktemp)"
LOG1="$(mktemp)"
LOG2="$(mktemp)"
trap 'rm -f "$DISK" "$LOG1" "$LOG2"' EXIT

truncate -s 1M "$DISK"

run_boot() {
    local log="$1"

    set +e
    timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot \
        -drive file="$DISK",if=none,id=rbd0,format=raw \
        -device virtio-blk-pci,drive=rbd0 >"$log" 2>&1
    local rc=$?
    set -e

    if [ "$rc" -ne 0 ]; then
        echo "[FAIL] QEMU exited with status $rc (expected clean ACPI poweroff)" >&2
        cat "$log" >&2
        exit 1
    fi
}

require_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"

    if ! grep -q "$marker" "$log"; then
        echo "[FAIL] $description ($marker missing)" >&2
        cat "$log" >&2
        exit 1
    fi
}

run_boot "$LOG1"

require_marker "$LOG1" 'RBOS_L5_RAMFS_OK' 'RAMFS create/write/read failed'
require_marker "$LOG1" 'RBOS_L5_TMPFS_SUFFIX_OK SIZE=6' 'TmpFS fd write did not preserve suffix'
require_marker "$LOG1" 'RBOS_L5_TMPFS_EOF_OK SIZE=5' 'TmpFS fd write did not zero-fill past EOF'
require_marker "$LOG1" 'RBOS_L5_TMPFS_QUOTA_OK BYTES=8 MAX=8' 'TmpFS quota accounting failed'
require_marker "$LOG1" 'RBOS_L5_TMPFS_UNLINK_OK BYTES=0' 'TmpFS unlink did not reclaim quota'
require_marker "$LOG1" 'RBOS_L5_TMPFS_OK' 'TmpFS layer did not complete'
require_marker "$LOG1" 'RBOS_L5_TMPFS_ADVERSARIAL_OK' 'TmpFS adversarial quota/reclamation/fd checks failed'
require_marker "$LOG1" 'RBOS_L5_VFS_PATHS_OK' 'VFS strict path validation checks failed'
require_marker "$LOG1" 'RBOS_L5_TMPFS_VFS_HARDENING_OK CHECKS=8' 'TmpFS/VFS hardening assertions failed'
require_marker "$LOG1" 'RBOS_L5_VFS_MOUNT_REPLACE_OK' 'VFS descendant mount preservation checks failed'
require_marker "$LOG1" 'RBOS_L5_DEVFS_MODE_OK' 'DevFS mode permission checks failed'
require_marker "$LOG1" 'RBOS_L5_DEVFS_OK' 'DevFS device nodes were not mounted'
require_marker "$LOG1" 'RBOS_L5_VFS_MOUNT_OK' 'VFS mount layer did not register mounts'
require_marker "$LOG1" 'RBOS_L5_TARFS_LIST_OK' 'TarFS listing failed'
require_marker "$LOG1" 'RBOS_L5_TARFS_ENTRY /etc/motd' 'TarFS listing did not include /etc/motd'
require_marker "$LOG1" 'RBOS_L5_TARFS_READ_OK' 'TarFS file read failed'
require_marker "$LOG1" 'RBOS_L5_TARFS_OK' 'TarFS initrd loader failed'
require_marker "$LOG1" 'RBOS_L5_SIMPLEFS_FORMAT_OK' 'SimpleFS did not format a blank disk'
require_marker "$LOG1" 'RBOS_L5_SIMPLEFS_WRITE_OK' 'SimpleFS file write failed'
require_marker "$LOG1" 'RBOS_L5_SIMPLEFS_READ_OK' 'SimpleFS file read failed'
require_marker "$LOG1" 'RBOS_L5_SIMPLEFS_LIST_OK' 'SimpleFS directory listing failed'
require_marker "$LOG1" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS fresh mount marker missing'
require_marker "$LOG1" 'RBOS_L5_BOOT_OK' 'Layer 5 boot marker missing'

if ! grep -Eq 'RBOS_L5_TMPFS_QUOTA_OK BYTES=8 MAX=8' "$LOG1"; then
    echo "[FAIL] TmpFS quota accounting exact marker mismatch" >&2
    cat "$LOG1" >&2
    exit 1
fi
if ! grep -Eq 'RBOS_L5_TMPFS_UNLINK_OK BYTES=0' "$LOG1"; then
    echo "[FAIL] TmpFS unlink reclaim exact marker mismatch" >&2
    cat "$LOG1" >&2
    exit 1
fi
if ! grep -Eq 'RBOS_L5_TMPFS_VFS_HARDENING_OK CHECKS=8' "$LOG1"; then
    echo "[FAIL] TmpFS/VFS hardening check count mismatch" >&2
    cat "$LOG1" >&2
    exit 1
fi
if grep -q 'RBOS_L5_FAIL' "$LOG1"; then
    echo "[FAIL] Layer 5 self-test reported a failure" >&2
    cat "$LOG1" >&2
    exit 1
fi

run_boot "$LOG2"

require_marker "$LOG2" 'RBOS_L5_SIMPLEFS_REMOUNT_OK' 'SimpleFS did not remount an existing filesystem'
require_marker "$LOG2" 'RBOS_L5_SIMPLEFS_PERSIST_OK' 'SimpleFS file did not persist across reboot'
require_marker "$LOG2" 'RBOS_L5_SIMPLEFS_WRITE_OK' 'SimpleFS rewrite after remount failed'
require_marker "$LOG2" 'RBOS_L5_SIMPLEFS_READ_OK' 'SimpleFS read after remount failed'
require_marker "$LOG2" 'RBOS_L5_SIMPLEFS_OK FRESH=0' 'SimpleFS remount marker missing'
require_marker "$LOG2" 'RBOS_L5_BOOT_OK' 'Layer 5 boot marker missing on reboot'

if ! grep -Eq 'RBOS_L5_TARFS_LIST_OK.*COUNT=' "$LOG1"; then
    echo "[FAIL] TarFS listing marker missing entry count" >&2
    cat "$LOG1" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L5_SIMPLEFS_READ_OK.*CHECKSUM=' "$LOG1"; then
    echo "[FAIL] SimpleFS read marker missing payload checksum" >&2
    cat "$LOG1" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L5_SIMPLEFS_PERSIST_OK.*CHECKSUM=' "$LOG2"; then
    echo "[FAIL] SimpleFS persistence marker missing payload checksum" >&2
    cat "$LOG2" >&2
    exit 1
fi

echo "[PASS] vfs-storage: VFS mount layer, RAMFS, TmpFS, DevFS, TarFS listing and persistent SimpleFS verified in headless QEMU"
