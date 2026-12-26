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
timeout 45 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot \
    -device virtio-gpu-pci,id=gpu0 \
    -device virtio-keyboard-pci,id=kbd0 \
    -device virtio-mouse-pci,id=mouse0 >"$LOG" 2>&1
QEMU_RC=$?
set -e

check_marker() {
    if ! grep -qF "$1" "$LOG"; then
        echo "[FAIL] $2" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

check_marker 'RBOS_L4_VIRTIO_GPU_DRIVER_OK' 'virtio-gpu driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_GPU_OK' 'virtio-gpu scanout self-test failed'
check_marker 'RBOS_L4_VIRTIO_INPUT_DRIVER_OK' 'virtio-input driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_INPUT_OK' 'virtio-input HID probe failed'
check_marker 'RBOS_L6_DESKTOP_READY' 'desktop compositor did not become ready'
check_marker 'RBOS_L6_DESKTOP_INPUT_ROUTE_OK' 'desktop VirtIO-Input routing self-test failed'
check_marker 'RBOS_L6_DESKTOP_OK' 'desktop compositor frame marker missing'
check_marker 'RBOS_L6_DESKTOP_COMPOSITOR_OK' 'desktop compositor fiber did not start'
check_marker 'RBOS_L6_BOOT_OK' 'Layer 6 boot marker missing'

if grep -q 'RBOS_L6_DESKTOP_ABSENT' "$LOG"; then
    echo "[FAIL] desktop compositor reported the VirtIO-GPU as absent" >&2
    cat "$LOG" >&2
    exit 1
fi

if grep -Eq 'RBOS_L6_DESKTOP_(PRESENT|RENDER|SELFTEST|SPAWN)_FAIL|RBOS_L6_DESKTOP_INPUT_ROUTE_FAIL' "$LOG"; then
    echo "[FAIL] desktop compositor reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L6_DESKTOP_READY .*INPUT=1' "$LOG"; then
    echo "[FAIL] desktop did not route the VirtIO-Input device into the workspace" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L6_DESKTOP_OK .*WINDOWS=[1-9a-f].*CHECKSUM=' "$LOG"; then
    echo "[FAIL] desktop marker missing composited window count or framebuffer checksum" >&2
    cat "$LOG" >&2
    exit 1
fi

CHECKSUM="$(sed -n 's/.*RBOS_L6_DESKTOP_OK .*CHECKSUM=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"
if [ -z "$CHECKSUM" ] || [ "$CHECKSUM" = "0" ]; then
    echo "[FAIL] desktop framebuffer checksum is missing or zero" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] desktop-wm: 2D compositor, terminal workspace, VirtIO-GPU scanout and VirtIO-Input cursor routing verified in headless QEMU"
