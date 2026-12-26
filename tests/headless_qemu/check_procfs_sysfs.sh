#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

make iso

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

DISK="$WORK/rbos-procfs.img"
LOG="$WORK/qemu.log"
truncate -s 1M "$DISK"

set +e
timeout 60 qemu-system-x86_64 -smp 2 -cdrom rbos.iso -serial stdio \
    -display none -no-reboot \
    -drive file="$DISK",if=none,id=rbd0,format=raw \
    -device virtio-blk-pci,drive=rbd0 >"$LOG" 2>&1
QEMU_RC=$?
set -e

fail_log() {
    echo "[FAIL] $*" >&2
    cat "$LOG" >&2
    exit 1
}

require_marker() {
    local marker="$1"
    local description="$2"

    if ! grep -qF "$marker" "$LOG"; then
        fail_log "$description ($marker missing)"
    fi
}

forbid_marker() {
    local marker="$1"
    local description="$2"

    if grep -qF "$marker" "$LOG"; then
        fail_log "$description ($marker present)"
    fi
}

hexdec() {
    printf '%d' "0x$1"
}

field() {
    local line="$1"
    local name="$2"

    printf '%s\n' "$line" | sed -n "s/.* ${name}=\\([0-9a-f]*\\).*/\\1/p"
}

require_marker 'RBOS_L5_PROC_OK' 'ProcFS did not expose CPU and memory state'
require_marker 'RBOS_L5_SYSFS_CPU_OK' 'SysFS did not expose live CPU state'
require_marker 'RBOS_L5_SYSFS_MEM_OK' 'SysFS did not expose live memory state'
require_marker 'RBOS_L5_SYSFS_DEV_OK' 'SysFS did not enumerate PCI device state'
require_marker 'RBOS_L5_SYSFS_BLOCK_OK' 'SysFS did not expose block device state'
require_marker 'RBOS_L5_SYSFS_OK' 'SysFS mount/summary marker missing'
require_marker 'RBOS_L5_PROC_SYSFS_OK' 'ProcFS/SysFS integration marker missing'
require_marker 'RBOS_L5_VFS_MOUNT_OK' 'VFS mount layer did not register ProcFS/SysFS'
require_marker 'RBOS_L5_BOOT_OK' 'Layer 5 boot marker missing'
forbid_marker 'RBOS_L5_FAIL' 'Layer 5 filesystem self-test reported a failure'
forbid_marker 'RBOS_L5_SELFTEST_FAIL' 'Layer 5 self-test reported a failure'

PROC="$(grep -F 'RBOS_L5_PROC_OK' "$LOG" | tail -n 1)"
PROC_FILES="$(field "$PROC" FILES)"
PROC_CPUS="$(field "$PROC" CPUS)"
PROC_CPUINFO="$(field "$PROC" CPUINFO)"
if [ -z "$PROC_FILES" ] || [ -z "$PROC_CPUS" ] || [ -z "$PROC_CPUINFO" ]; then
    fail_log "ProcFS summary marker is missing fields"
fi
if [ "$(hexdec "$PROC_FILES")" -lt 4 ]; then
    fail_log "ProcFS exposed fewer than four kernel state files"
fi
if [ "$(hexdec "$PROC_CPUS")" -ne 2 ] || [ "$(hexdec "$PROC_CPUINFO")" -ne 2 ]; then
    fail_log "ProcFS CPU inventory does not match the two-CPU QEMU configuration"
fi

SYS="$(grep -F 'RBOS_L5_SYSFS_OK' "$LOG" | tail -n 1)"
SYS_CPUS="$(field "$SYS" CPUS)"
SYS_DEVICES="$(field "$SYS" DEVICES)"
SYS_BLOCK="$(field "$SYS" BLOCK)"
SYS_ENTRIES="$(field "$SYS" ENTRIES)"
if [ -z "$SYS_CPUS" ] || [ -z "$SYS_DEVICES" ] || \
   [ -z "$SYS_BLOCK" ] || [ -z "$SYS_ENTRIES" ]; then
    fail_log "SysFS summary marker is missing fields"
fi
if [ "$(hexdec "$SYS_CPUS")" -ne 2 ]; then
    fail_log "SysFS CPU inventory does not match the two-CPU QEMU configuration"
fi
if [ "$(hexdec "$SYS_DEVICES")" -eq 0 ]; then
    fail_log "SysFS enumerated no PCI devices"
fi
if [ "$(hexdec "$SYS_BLOCK")" -ne 1 ]; then
    fail_log "SysFS did not expose the attached virtio block device"
fi
if [ "$(hexdec "$SYS_ENTRIES")" -lt 4 ]; then
    fail_log "SysFS exposed fewer than four top-level object classes"
fi

DEV="$(grep -F 'RBOS_L5_SYSFS_DEV_OK' "$LOG" | tail -n 1)"
DEV_COUNT="$(field "$DEV" DEVICES)"
if [ -z "$DEV_COUNT" ] || [ "$(hexdec "$DEV_COUNT")" -ne "$(hexdec "$SYS_DEVICES")" ]; then
    fail_log "SysFS device counter markers disagree"
fi

if [ "$QEMU_RC" -ne 0 ]; then
    fail_log "QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)"
fi

echo "[PASS] procfs-sysfs: live CPU, memory and PCI/block device state exported through ProcFS and SysFS VFS mounts and verified in headless QEMU"
