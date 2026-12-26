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

fail_log() {
    local log="$1"
    shift
    echo "[FAIL] $*" >&2
    cat "$log" >&2
    exit 1
}

run_boot() {
    local log="$1"
    local rc

    set +e
    timeout 60 qemu-system-x86_64 -smp 2 -cdrom rbos.iso -serial stdio \
        -display none -no-reboot \
        -drive file="$DISK",if=none,id=rbd0,format=raw \
        -device virtio-blk-pci,drive=rbd0 >"$log" 2>&1
    rc=$?
    set -e

    if [ "$rc" -ne 0 ]; then
        fail_log "$log" "QEMU exited with status $rc (expected clean ACPI poweroff)"
    fi

    # Normalize serial CRLF line endings so anchored assertions are exact.
    tr -d '\r' <"$log" >"$log.clean"
    mv "$log.clean" "$log"
}

require_exact() {
    local log="$1"
    local marker="$2"
    local description="$3"

    if ! grep -Fxq -- "$marker" "$log"; then
        fail_log "$log" "$description (exact line missing: $marker)"
    fi
}

require_regex() {
    local log="$1"
    local pattern="$2"
    local description="$3"

    if ! grep -Eq -- "$pattern" "$log"; then
        fail_log "$log" "$description (anchored pattern missing: $pattern)"
    fi
}

forbid_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"

    if grep -Fq -- "$marker" "$log"; then
        fail_log "$log" "$description ($marker present)"
    fi
}

check_common_boot() {
    local log="$1"

    require_exact "$log" 'RBOS_L1_SMP_BOOT_OK CPUS=2 ONLINE=2' 'SMP two-core boot marker missing'
    require_exact "$log" 'RBOS_L5_TMPFS_VFS_SMP_OK CPUS=2' 'SMP concurrent lookup-vs-unlink race check did not run on two CPUs'
    require_exact "$log" 'RBOS_L5_TMPFS_VFS_HARDENING_OK CHECKS=54' 'TmpFS/VFS hardening assertion count mismatch'
    require_exact "$log" 'RBOS_L5_TMPFS_STATE_MAGIC_RETAIN_OK' 'Kernel tmpfs state magic/duplicate-retain checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_ROLLBACK_FAULT_OK' 'Kernel tmpfs multi-block write rollback fault-injection checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_OVER128_FULL_VALIDATION_OK' 'Kernel tmpfs >128-node full validation check failed'
    require_exact "$log" 'RBOS_L5_TMPFS_CROSS_MOUNT_OWNERSHIP_OK' 'Kernel tmpfs cross-mount ownership confusion check failed'
    require_exact "$log" 'RBOS_L5_TMPFS_CROSS_OWNER_BLOCK_OK' 'Kernel tmpfs cross-inode block ownership check failed'
    require_exact "$log" 'RBOS_L5_TMPFS_SCRUB_CORRUPT_SAFE_OK' 'Kernel tmpfs corrupt scrub-loop preflight check failed'
    require_exact "$log" 'RBOS_L5_TMPFS_FORGED_NAME_TARGET_OK' 'Kernel tmpfs forged node/device name validation check failed'
    require_exact "$log" 'RBOS_L5_VFS_PATH_EDGE_OK' 'Kernel VFS path edge-case checks failed'
    require_exact "$log" 'RBOS_L5_VFS_UTF8_EDGE_OK' 'Kernel VFS UTF-8 control rejection checks failed'
    require_exact "$log" 'RBOS_L5_VFS_ALIAS_EDGE_OK' 'Kernel VFS alias/duplicate mount rejection checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_TREE_REJECT_OK' 'Kernel tmpfs corrupt inode/radix tree checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_ACCOUNTING_FAIL_CLOSED_OK' 'Kernel tmpfs accounting fail-closed checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_REMOVE_RELEASE_FAIL_CLOSED_OK' 'Kernel tmpfs remove/release fail-closed checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_REFCOUNT_FAIL_CLOSED_OK' 'Kernel tmpfs refcount undercount fail-closed checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_REGISTERED_RELEASE_CLEANUP_OK' 'Kernel tmpfs registered malformed-node release cleanup checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_DEVICE_SEMANTICS_OK' 'Kernel tmpfs device-node zero-accounting checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_SIBLING_DEPTH_OK' 'Kernel tmpfs bounded sibling-chain validation checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_EXACT_ACCOUNTING_OK' 'Kernel tmpfs exact multi-node accounting checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_LIMIT_PARITY_OK' 'Kernel tmpfs C limit parity checks failed'
    require_exact "$log" 'RBOS_L5_VFS_PATHS_OK' 'VFS strict path validation checks failed'
    require_exact "$log" 'RBOS_L5_TMPFS_ADVERSARIAL_OK' 'TmpFS adversarial quota/reclamation/fd checks failed'
    forbid_marker "$log" 'RBOS_L5_FAIL' 'Layer 5 self-test reported a failure'
    forbid_marker "$log" 'RBOS_L5_SELFTEST_FAIL' 'Layer 5 self-test failed'
    forbid_marker "$log" 'RBOS_L1_SMP_FAIL' 'SMP bring-up reported a failure'
    forbid_marker "$log" 'RBOS_L1_SMP_SKIP' 'SMP bring-up was skipped'
}

run_boot "$LOG1"

require_regex "$LOG1" '^RBOS_L5_RAMFS_OK SIZE=[0-9a-f]+ FILES=2$' 'RAMFS create/write/read failed'
require_exact "$LOG1" 'RBOS_L5_TMPFS_SUFFIX_OK SIZE=6' 'TmpFS fd write did not preserve suffix'
require_exact "$LOG1" 'RBOS_L5_TMPFS_QUOTA_OK BYTES=8 MAX=8' 'TmpFS quota accounting failed'
require_exact "$LOG1" 'RBOS_L5_TMPFS_EOF_OK SIZE=5' 'TmpFS fd write did not zero-fill past EOF'
require_exact "$LOG1" 'RBOS_L5_TMPFS_UNLINK_OK BYTES=0' 'TmpFS unlink did not reclaim quota'
require_exact "$LOG1" 'RBOS_L5_TMPFS_OK' 'TmpFS layer did not complete'
require_exact "$LOG1" 'RBOS_L5_VFS_MOUNT_REPLACE_OK' 'VFS descendant mount preservation checks failed'
require_exact "$LOG1" 'RBOS_L5_DEVFS_MODE_OK' 'DevFS mode permission checks failed'
require_exact "$LOG1" 'RBOS_L5_DEVFS_OK NODES=4' 'DevFS device nodes were not mounted'
require_regex "$LOG1" '^RBOS_L5_VFS_MOUNT_OK MOUNTS=[0-9a-f]+$' 'VFS mount layer did not register mounts'
require_exact "$LOG1" 'RBOS_L5_TARFS_LIST_OK COUNT=7' 'TarFS listing failed'
require_exact "$LOG1" 'RBOS_L5_TARFS_ENTRY /etc/motd TYPE=2 SIZE=20' 'TarFS listing did not include /etc/motd'
require_regex "$LOG1" '^RBOS_L5_TARFS_READ_OK PATH=/etc/motd SIZE=20 CHECKSUM=[0-9a-f]+$' 'TarFS file read failed'
require_exact "$LOG1" 'RBOS_L5_TARFS_OK FILES=7' 'TarFS initrd loader failed'
require_exact "$LOG1" 'RBOS_L5_SIMPLEFS_FORMAT_OK' 'SimpleFS did not format a blank disk'
require_exact "$LOG1" 'RBOS_L5_SIMPLEFS_WRITE_OK SIZE=24' 'SimpleFS file write failed'
require_regex "$LOG1" '^RBOS_L5_SIMPLEFS_READ_OK SIZE=24 CHECKSUM=[0-9a-f]+$' 'SimpleFS file read failed'
require_exact "$LOG1" 'RBOS_L5_SIMPLEFS_LIST_OK ENTRIES=2' 'SimpleFS directory listing failed'
require_exact "$LOG1" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS fresh mount marker missing'
require_exact "$LOG1" 'RBOS_L5_BOOT_OK' 'Layer 5 boot marker missing'
check_common_boot "$LOG1"

run_boot "$LOG2"

require_exact "$LOG2" 'RBOS_L5_SIMPLEFS_REMOUNT_OK' 'SimpleFS did not remount an existing filesystem'
require_regex "$LOG2" '^RBOS_L5_SIMPLEFS_PERSIST_OK SIZE=24 CHECKSUM=[0-9a-f]+$' 'SimpleFS file did not persist across reboot'
require_exact "$LOG2" 'RBOS_L5_SIMPLEFS_WRITE_OK SIZE=24' 'SimpleFS rewrite after remount failed'
require_regex "$LOG2" '^RBOS_L5_SIMPLEFS_READ_OK SIZE=24 CHECKSUM=[0-9a-f]+$' 'SimpleFS read after remount failed'
require_exact "$LOG2" 'RBOS_L5_SIMPLEFS_OK FRESH=0' 'SimpleFS remount marker missing'
require_exact "$LOG2" 'RBOS_L5_BOOT_OK' 'Layer 5 boot marker missing on reboot'
check_common_boot "$LOG2"

echo "[PASS] vfs-storage: VFS mount layer, RAMFS, TmpFS, DevFS, TarFS listing, SMP concurrent lookup/unlink hardening and persistent SimpleFS verified in headless QEMU"
