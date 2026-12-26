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
DISK="$(mktemp)"
trap 'rm -f "$LOG" "$DISK"' EXIT

truncate -s 1M "$DISK"

set +e
timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot \
    -drive file="$DISK",if=none,id=rbd0,format=raw \
    -device virtio-blk-pci,drive=rbd0 \
    -device virtio-gpu-pci,id=gpu0 >"$LOG" 2>&1
QEMU_RC=$?
set -e

check_marker() {
    if ! grep -q "$1" "$LOG"; then
        echo "[FAIL] $2" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

check_marker 'RBOS_L4_PCI_SCAN_OK' 'PCI enumeration marker missing'
check_marker 'RBOS_L4_VIRTIO_BLK_DRIVER_OK' 'virtio-blk driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_BLK_READWRITE_OK' 'virtio-blk read/write self-test failed'
check_marker 'RBOS_L4_VIRTIO_BLK_OK' 'virtio-blk completion marker missing'
check_marker 'RBOS_L4_VIRTIO_GPU_DRIVER_OK' 'virtio-gpu driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_GPU_SCANOUT_OK' 'virtio-gpu scanout self-test failed'
check_marker 'RBOS_L4_VIRTIO_GPU_OK' 'virtio-gpu completion marker missing'
check_marker 'RBOS_L4_DRIVERS_OK' 'Layer 4 drivers did not report full success'
check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'

if ! grep -Eq 'RBOS_L4_VIRTIO_BLK_OK.*SECTOR_SIZE=' "$LOG"; then
    echo "[FAIL] virtio-blk marker missing capacity/sector/checksum fields" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_VIRTIO_GPU_OK.*CHECKSUM=' "$LOG"; then
    echo "[FAIL] virtio-gpu marker missing framebuffer checksum" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] virtio-blk-gpu: VirtIO block read/write and GPU scanout verified in headless QEMU"
