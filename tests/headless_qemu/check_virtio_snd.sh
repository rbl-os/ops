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
timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot \
    -audiodev none,id=snd0 \
    -device virtio-sound-pci,audiodev=snd0 >"$LOG" 2>&1
QEMU_RC=$?
set -e

check_marker() {
    if ! grep -qF "$1" "$LOG"; then
        echo "[FAIL] $2" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

check_marker 'RBOS_L4_VIRTIO_SND_DRIVER_OK' 'virtio-snd driver did not initialize'
check_marker 'RBOS_L4_VIRTIO_SND_PCM_OK' 'virtio-snd PCM stream information query failed'
check_marker 'RBOS_L4_VIRTIO_SND_TX_OK' 'virtio-snd PCM transmit queue did not complete'
check_marker 'RBOS_L4_VIRTIO_SND_OK' 'virtio-snd PCM stream self-test failed'
check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'

if grep -Eq 'RBOS_L4_VIRTIO_SND_(FAIL|ABSENT)' "$LOG"; then
    echo "[FAIL] virtio-snd driver reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_VIRTIO_SND_PCM_OK .*STREAM=0 .*DIR=OUT .*FORMATS=[0-9a-f]+ .*RATES=[0-9a-f]+ .*CHANNELS_MIN=[0-9a-f]+ .*CHANNELS_MAX=[0-9a-f]+' "$LOG"; then
    echo "[FAIL] virtio-snd PCM information marker is missing its stream capabilities" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_VIRTIO_SND_TX_OK STATUS=8000 .*BYTES=[1-9a-f][0-9a-f]* .*LATENCY=[0-9a-f]+ .*CHECKSUM=[0-9a-f]+' "$LOG"; then
    echo "[FAIL] virtio-snd TX completion marker is missing a successful status or payload" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_VIRTIO_SND_OK .*STREAMS=[1-9a-f][0-9a-f]* .*JACKS=[0-9a-f]+ .*CHMAPS=[0-9a-f]+ .*BUFFER=[1-9a-f][0-9a-f]* .*PERIOD=[1-9a-f][0-9a-f]* .*FORMAT=5 .*RATE=7 .*CHANNELS=2 .*TX_BYTES=[1-9a-f][0-9a-f]*' "$LOG"; then
    echo "[FAIL] virtio-snd PCM stream marker is missing negotiated stream parameters" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] virtio-snd: VirtIO-Sound PCM info, SET_PARAMS, PREPARE/START/STOP/RELEASE and TX queue verified in headless QEMU"
