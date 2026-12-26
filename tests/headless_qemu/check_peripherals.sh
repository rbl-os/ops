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
NVME="$(mktemp)"
trap 'rm -f "$LOG" "$NVME"' EXIT

truncate -s 16M "$NVME"

set +e
timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot \
    -netdev user,id=net0 \
    -device virtio-net-pci,netdev=net0,mac=52:54:00:52:42:4f \
    -device virtio-keyboard-pci,id=kbd0 \
    -device virtio-mouse-pci,id=mouse0 \
    -drive file="$NVME",if=none,id=nvme0,format=raw \
    -device nvme,serial=rbos011,drive=nvme0 >"$LOG" 2>&1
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
check_marker 'RBOS_L4_VIRTIO_NET_DRIVER_OK' 'virtio-net driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_NET_FRAME_OK' 'virtio-net Ethernet frame transmission failed'
check_marker 'RBOS_L4_VIRTIO_NET_OK' 'virtio-net MAC probe marker missing'
check_marker 'RBOS_L4_VIRTIO_INPUT_DRIVER_OK' 'virtio-input driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_INPUT_OK' 'virtio-input HID probe failed'
check_marker 'RBOS_L4_ACPI_OK' 'ACPI FADT/S5 shutdown state was not discovered'
check_marker 'RBOS_L4_NVME_DRIVER_OK' 'NVMe controller did not initialize'
check_marker 'RBOS_L4_NVME_OK' 'NVMe read/write self-test failed'
check_marker 'RBOS_L4_PERIPHERALS_OK' 'Layer 4b peripherals did not report full success'
check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'

if ! grep -Eq 'RBOS_L4_VIRTIO_NET_OK.*MAC=52:54:00:52:42:4f' "$LOG"; then
    echo "[FAIL] virtio-net marker does not contain the probed QEMU MAC" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_VIRTIO_NET_OK.*TX_FRAMES=' "$LOG"; then
    echo "[FAIL] virtio-net marker missing transmitted frame count" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ACPI_OK.*PM1A=' "$LOG"; then
    echo "[FAIL] ACPI marker missing PM1a control state" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_NVME_OK.*NSZE=' "$LOG"; then
    echo "[FAIL] NVMe marker missing namespace capacity" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI S5 poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] virtio-peripherals: VirtIO-Net frames, VirtIO-Input HID, ACPI S5 poweroff and NVMe verified in headless QEMU"
