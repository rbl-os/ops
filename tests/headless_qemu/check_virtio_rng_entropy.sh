#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

make iso

RNG_LOG="$(mktemp)"
NO_RNG_LOG="$(mktemp)"
trap 'rm -f "$RNG_LOG" "$NO_RNG_LOG"' EXIT

require_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"
    if ! grep -qF "$marker" "$log"; then
        echo "[FAIL] $description ($marker missing)" >&2
        cat "$log" >&2
        exit 1
    fi
}

forbid_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"
    if grep -qF "$marker" "$log"; then
        echo "[FAIL] $description ($marker present)" >&2
        cat "$log" >&2
        exit 1
    fi
}

run_boot() {
    local log="$1"
    shift

    set +e
    timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
        -no-reboot "$@" >"$log" 2>&1
    local rc=$?
    set -e

    if [ "$rc" -ne 0 ]; then
        echo "[FAIL] QEMU exited with status $rc (expected clean ACPI poweroff)" >&2
        cat "$log" >&2
        exit 1
    fi
}

run_boot "$RNG_LOG" -device virtio-rng-pci
run_boot "$NO_RNG_LOG"

require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_INIT_OK' 'early-boot entropy pool was not initialized'
require_marker "$RNG_LOG" 'RBOS_L4_VIRTIO_CAP_OK' 'virtio PCI capability bounds self-test failed'
require_marker "$RNG_LOG" 'RBOS_L4_VIRTIO_RNG_DRIVER_OK' 'virtio-rng driver did not initialize'
require_marker "$RNG_LOG" 'RBOS_L4_VIRTIO_RNG_OK' 'virtio-rng entropy read self-test failed'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_SEEDED SOURCE=virtio-rng' 'virtio-rng entropy was not mixed into the pool'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_SHA256_OK' 'SHA-256 entropy primitive self-test failed'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_QUALITY_OK' 'entropy source quality gate did not reject weak seed material'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_UNTRUSTED_OK' 'untrusted entropy contributions were incorrectly credited as strong seeds'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_RESEED_OK' 'entropy pool reseeding did not change the output stream'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_CHUNKED_OK' 'chunked large entropy request did not complete'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_GETRANDOM_OK' 'getrandom helper rejected a valid request'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_SELFTEST_OK' 'entropy pool self-test summary marker missing'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_BOOT_OK' 'entropy boot marker missing'
require_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_CONCURRENCY_OK' 'concurrent entropy readers did not produce distinct output'
require_marker "$RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_OK' '/dev/random and /dev/urandom did not return entropy bytes'
require_marker "$RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_WRITE_OK' 'writes to /dev/random and /dev/urandom were not mixed into the entropy pool'
require_marker "$RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_WRITE_CAP_OK' 'large devfs random writes were not bounded into fixed chunks'
require_marker "$RNG_LOG" 'RBOS_L6_GETRANDOM_OK' 'userland getrandom wrapper did not return entropy'
require_marker "$RNG_LOG" 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'
require_marker "$RNG_LOG" 'RBOS_L6_BOOT_OK' 'Layer 6 boot marker missing'

forbid_marker "$RNG_LOG" 'RBOS_L4_VIRTIO_CAP_FAIL' 'virtio PCI capability bounds self-test failed'
forbid_marker "$RNG_LOG" 'RBOS_L4_VIRTIO_RNG_FAIL' 'virtio-rng driver reported a failure'
forbid_marker "$RNG_LOG" 'RBOS_L4_VIRTIO_RNG_ABSENT' 'virtio-rng device was not discovered'
forbid_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_FAIL' 'entropy pool self-test reported a failure'
forbid_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_SELFTEST_FAIL' 'entropy pool self-test aborted'
forbid_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_NOT_READY' 'entropy pool stayed unseeded with a virtio-rng device'
forbid_marker "$RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_NOT_READY' 'devfs random nodes were not readable with a virtio-rng device'
forbid_marker "$RNG_LOG" 'RBOS_L4_ENTROPY_CONCURRENCY_FAIL' 'concurrent entropy readers collided'
forbid_marker "$RNG_LOG" 'RBOS_L6_GETRANDOM_FAIL' 'userland getrandom wrapper failed'

if ! grep -Eq 'RBOS_L4_VIRTIO_RNG_OK .*BYTES=[1-9a-f][0-9a-f]* .*MAX_BYTES=[0-9a-f]+ .*SEEDED=[1-9a-f][0-9a-f]* .*CHECKSUM=[1-9a-f][0-9a-f]* .*CFG_LEN=[1-9a-f][0-9a-f]* QUALITY=1' "$RNG_LOG"; then
    echo "[FAIL] virtio-rng marker is missing read bytes, max-bytes, seed bytes, checksum, config length or quality fields" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ENTROPY_RESEED_OK KEY_CHANGED=1 RESEEDS=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] reseed marker did not prove key/state changed" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ENTROPY_CHUNKED_OK BYTES=[1-9a-f][0-9a-f]* DISTINCT=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] chunked entropy marker is missing byte/diversity counts" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L5_DEVFS_RANDOM_WRITE_OK RANDOM=1 URANDOM=1 RESEEDS=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] devfs random write marker is missing reseed credit" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ENTROPY_SEEDED SOURCE=virtio-rng BYTES=[1-9a-f][0-9a-f]* EVENTS=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] early-boot seed marker is missing mixed byte/event counts" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ENTROPY_SELFTEST_OK SEED_EVENTS=[1-9a-f][0-9a-f]* SEED_BYTES=[1-9a-f][0-9a-f]* GENERATED=[1-9a-f][0-9a-f]* DISTINCT=[1-9a-f][0-9a-f]* CHECKSUM=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] entropy self-test marker is missing seed/generated/diversity fields" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ENTROPY_CONCURRENCY_OK READERS=[1-9a-f][0-9a-f]* BYTES=[1-9a-f][0-9a-f]* DISTINCT=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] concurrency marker is missing reader/byte/diversity counts" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L5_DEVFS_RANDOM_OK RANDOM=[1-9a-f][0-9a-f]* URANDOM=[1-9a-f][0-9a-f]* DISTINCT=[1-9a-f][0-9a-f]* CHECKSUM=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] devfs random marker is missing exact length or diversity fields" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L6_GETRANDOM_OK BYTES=[1-9a-f][0-9a-f]* CHECKSUM=[1-9a-f][0-9a-f]*' "$RNG_LOG"; then
    echo "[FAIL] userland getrandom marker is missing byte count or checksum" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

INIT_LINE="$(grep -nF 'RBOS_L4_ENTROPY_INIT_OK' "$RNG_LOG" | head -n 1 | cut -d: -f1)"
RNG_LINE="$(grep -nF 'RBOS_L4_VIRTIO_RNG_DRIVER_OK' "$RNG_LOG" | head -n 1 | cut -d: -f1)"
if [ -z "$INIT_LINE" ] || [ -z "$RNG_LINE" ] || [ "$INIT_LINE" -ge "$RNG_LINE" ]; then
    echo "[FAIL] entropy pool was not initialized before the virtio-rng boot seeding stage" >&2
    cat "$RNG_LOG" >&2
    exit 1
fi

require_marker "$NO_RNG_LOG" 'RBOS_L4_VIRTIO_RNG_ABSENT' 'no-RNG boot did not report the absent virtio-rng device'
require_marker "$NO_RNG_LOG" 'RBOS_L4_VIRTIO_CAP_OK' 'no-RNG boot failed the virtio PCI capability bounds self-test'
require_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_NOT_READY SOURCE=unseeded' 'no-RNG boot did not gate the entropy pool'
require_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_SELFTEST_SKIP REASON=no_entropy_source' 'no-RNG boot did not skip the generate self-test safely'
require_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_SHA256_OK' 'no-RNG boot could not run the SHA-256 known-answer test'
require_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_QUALITY_OK' 'no-RNG boot did not validate the entropy quality gate'
require_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_UNTRUSTED_OK' 'no-RNG boot credited untrusted entropy as a strong seed'
require_marker "$NO_RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_WRITE_OK' 'no-RNG boot did not mix devfs random writes as untrusted input'
require_marker "$NO_RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_WRITE_CAP_OK' 'no-RNG boot did not bound large devfs random writes'
require_marker "$NO_RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_NOT_READY' '/dev/random did not reject reads without a real entropy source'
require_marker "$NO_RNG_LOG" 'RBOS_L6_GETRANDOM_FAIL' 'userland getrandom did not report EAGAIN without an entropy source'
require_marker "$NO_RNG_LOG" 'RBOS_L4_BOOT_OK' 'no-RNG boot did not complete Layer 4'
require_marker "$NO_RNG_LOG" 'RBOS_L6_BOOT_OK' 'no-RNG boot did not complete Layer 6'

forbid_marker "$NO_RNG_LOG" 'RBOS_L4_VIRTIO_CAP_FAIL' 'no-RNG boot failed the virtio PCI capability bounds self-test'

forbid_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_SEEDED' 'no-RNG boot reported a virtio-rng seed'
forbid_marker "$NO_RNG_LOG" 'RBOS_L4_VIRTIO_RNG_OK' 'no-RNG boot reported a virtio-rng read'
forbid_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_GETRANDOM_OK' 'no-RNG boot served weak getrandom output'
forbid_marker "$NO_RNG_LOG" 'RBOS_L5_DEVFS_RANDOM_OK' 'no-RNG boot served weak /dev/random output'
forbid_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_CONCURRENCY_OK' 'no-RNG boot served weak concurrent entropy output'
forbid_marker "$NO_RNG_LOG" 'RBOS_L6_GETRANDOM_OK' 'no-RNG boot served weak userland entropy output'
forbid_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_FAIL' 'no-RNG boot reported an unexpected entropy failure'
forbid_marker "$NO_RNG_LOG" 'RBOS_L4_ENTROPY_SELFTEST_FAIL' 'no-RNG boot aborted the entropy self-test'

echo "[PASS] virtio-rng-entropy: entropy gating, VirtIO-RNG seeding, SHA-256 reseeding, devfs random reads, concurrent readers and no-RNG EAGAIN behavior verified in headless QEMU"
