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
    -netdev user,id=net0 \
    -device virtio-net-pci,netdev=net0,mac=52:54:00:52:42:4f >"$LOG" 2>&1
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

require_marker 'RBOS_L4_VIRTIO_NET_DRIVER_OK' 'virtio-net driver did not initialize'
require_marker 'RBOS_L5_NET_INIT_OK' 'TCP/IP stack did not initialize'
require_marker 'RBOS_L5_NET_ARP_CACHE_OK' 'ARP cache add/lookup failed'
require_marker 'RBOS_L5_NET_ARP_LINK_OK' 'ARP request to the QEMU gateway was not answered'
require_marker 'RBOS_L5_NET_IPV4_TX_OK' 'IPv4/UDP transmission over virtio-net failed'
require_marker 'RBOS_L5_NET_ICMP_LOOPBACK_OK' 'ICMP echo request/reply handling failed'
require_marker 'RBOS_L5_NET_UDP_LOOPBACK_OK' 'UDP loopback send/receive failed'
require_marker 'RBOS_L5_NET_TCP_LOOPBACK_OK' 'TCP loopback handshake/data/close failed'
require_marker 'RBOS_L5_NET_POSITIVE_OK' 'positive-path network counters were not clean'
require_marker 'RBOS_L5_NET_EDGE_OK' 'negative-path network hardening checks failed'
require_marker 'RBOS_L5_NET_TIMERS_OK' 'TCP retransmission/timer hardening checks failed'
require_marker 'RBOS_L5_NET_SELFTEST_ONLY' 'network stack scope marker missing'
require_marker 'RBOS_L5_NET_SELFTEST_OK' 'TCP/IP self-test summary marker missing'
require_marker 'RBOS_L5_NET_BOOT_OK' 'Layer 5 network boot marker missing'
require_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'
require_marker 'RBOS_L5_BOOT_OK' 'Layer 5 filesystem boot marker missing'

if grep -Eq 'RBOS_L5_NET_FAIL|RBOS_L5_NET_SELFTEST_FAIL' "$LOG"; then
    echo "[FAIL] TCP/IP self-test reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -qF 'RBOS_L5_NET_POSITIVE_OK IPERR=0 IPFRAG=0 IPFOREIGN=0 UDPDROP=0 TCPERR=0' "$LOG"; then
    echo "[FAIL] positive network path recorded checksum/fragment/foreign/udp/tcp errors" >&2
    cat "$LOG" >&2
    exit 1
fi

TIMERS="$(grep -F 'RBOS_L5_NET_TIMERS_OK' "$LOG" | tail -n 1)"
for FIELD in RETX TIMEOUT RTO; do
    if [[ ! "$TIMERS" =~ $FIELD=([0-9a-fA-F]+) ]]; then
        echo "[FAIL] network timer marker is missing the $FIELD field" >&2
        cat "$LOG" >&2
        exit 1
    fi
    if [ "${BASH_REMATCH[1]}" = "0" ]; then
        echo "[FAIL] network timer marker reports $FIELD=0" >&2
        cat "$LOG" >&2
        exit 1
    fi
done

SUMMARY="$(grep -F 'RBOS_L5_NET_SELFTEST_OK' "$LOG" | tail -n 1)"
for FIELD in ARP IP ICMP UDP TCP; do
    if [[ ! "$SUMMARY" =~ $FIELD=([0-9a-fA-F]+) ]]; then
        echo "[FAIL] network summary is missing the $FIELD counter" >&2
        cat "$LOG" >&2
        exit 1
    fi
    if [ "${BASH_REMATCH[1]}" = "0" ]; then
        echo "[FAIL] network summary reports $FIELD=0" >&2
        cat "$LOG" >&2
        exit 1
    fi
done

if ! grep -Eq 'RBOS_L5_NET_INIT_OK.*LINK=1' "$LOG"; then
    echo "[FAIL] TCP/IP stack did not bind to a live virtio-net link" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L5_NET_INIT_OK.*MAC=52:54:00:52:42:4f' "$LOG"; then
    echo "[FAIL] TCP/IP stack did not probe the configured QEMU MAC" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L5_NET_TCP_LOOPBACK_OK.*CLIENT=.*SERVER=' "$LOG"; then
    echo "[FAIL] TCP loopback marker is missing client/server state fields" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] net-tcpip: virtio-net ARP/IPv4 TX plus loopback-only ICMP/UDP/TCP, negative-path hardening and counter checks verified in headless QEMU"
