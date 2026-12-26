#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

make iso

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

CASE_LOG=""
CASE_IMG=""
CASE_RC=0

fail() {
    echo "[FAIL] $*" >&2
    if [ -n "$CASE_LOG" ] && [ -f "$CASE_LOG" ]; then
        cat "$CASE_LOG" >&2
    fi
    exit 1
}

check_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"

    grep -qF -- "$marker" "$log" ||
        fail "$description ($marker missing)"
}

check_regex() {
    local log="$1"
    local pattern="$2"
    local description="$3"

    grep -Eq -- "$pattern" "$log" ||
        fail "$description (pattern '$pattern' missing)"
}

reject_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"

    if grep -qF -- "$marker" "$log"; then
        fail "$description ($marker present)"
    fi
}

prefill_image() {
    local image="$1"

    python3 - "$image" <<'PY'
import sys

path = sys.argv[1]
pattern = bytes(range(256))
chunk = pattern * 256
with open(path, "r+b") as image:
    image.seek(0, 2)
    total = image.tell()
    image.seek(0)
    written = 0
    while written < total:
        piece = chunk[: min(len(chunk), total - written)]
        image.write(piece)
        written += len(piece)
PY
}

verify_region() {
    local image="$1"
    local offset="$2"
    local length="$3"
    local description="$4"

    if ! python3 - "$image" "$offset" "$length" <<'PY'
import sys

path = sys.argv[1]
offset = int(sys.argv[2], 0)
length = int(sys.argv[3], 0)
with open(path, "rb") as image:
    image.seek(offset)
    data = image.read(length)
if len(data) != length:
    raise SystemExit(1)
for index, value in enumerate(data):
    if value != (offset + index) & 0xFF:
        raise SystemExit(1)
PY
    then
        fail "$description (bytes modified outside the scratch region)"
    fi
}

run_case() {
    local name="$1"
    local size="$2"
    local extra="$3"
    local prefill="${4:-}"
    local serial="${5:-rbos015}"
    local device="nvme,serial=$serial,drive=nvme0"

    CASE_LOG="$TMP/$name.log"
    CASE_IMG="$TMP/$name.img"
    if [ -n "$size" ]; then
        truncate -s "$size" "$CASE_IMG"
        if [ "$prefill" = "prefill" ]; then
            prefill_image "$CASE_IMG"
        fi
    fi
    if [ -n "$extra" ]; then
        device="$device,$extra"
    fi

    set +e
    timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
        -no-reboot -drive file="$CASE_IMG",if=none,id=nvme0,format=raw \
        -device "$device" >"$CASE_LOG" 2>&1
    CASE_RC=$?
    set -e
}

run_case_readonly() {
    local name="$1"
    local size="$2"
    local extra="$3"
    local device="nvme,serial=rbos015,drive=nvme0"

    CASE_LOG="$TMP/$name.log"
    CASE_IMG="$TMP/$name.img"
    truncate -s "$size" "$CASE_IMG"
    if [ -n "$extra" ]; then
        device="$device,$extra"
    fi

    set +e
    timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
        -no-reboot -drive file="$CASE_IMG",if=none,id=nvme0,format=raw,readonly=on \
        -device "$device" >"$CASE_LOG" 2>&1
    CASE_RC=$?
    set -e
}

run_mixed_case() {
    local name="$1"

    CASE_LOG="$TMP/$name.log"
    CASE_IMG="$TMP/$name-nvme.img"
    VIRT_IMG="$TMP/$name-virt.img"
    truncate -s 64M "$CASE_IMG"
    prefill_image "$CASE_IMG"
    truncate -s 128M "$VIRT_IMG"
    prefill_image "$VIRT_IMG"

    set +e
    timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
        -no-reboot \
        -drive file="$VIRT_IMG",if=none,id=virtio0,format=raw \
        -device virtio-blk-pci,drive=virtio0 \
        -drive file="$CASE_IMG",if=none,id=nvme0,format=raw \
        -device nvme,serial=rbos015,drive=nvme0 >"$CASE_LOG" 2>&1
    CASE_RC=$?
    set -e
}

run_no_nvme() {
    CASE_LOG="$TMP/no-nvme.log"
    CASE_IMG=""

    set +e
    timeout 45 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
        -no-reboot >"$CASE_LOG" 2>&1
    CASE_RC=$?
    set -e
}

run_no_namespace() {
    CASE_LOG="$TMP/no-namespace.log"
    CASE_IMG=""

    set +e
    timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
        -no-reboot -device nvme,serial=rbos015 >"$CASE_LOG" 2>&1
    CASE_RC=$?
    set -e
}

# ---------------------------------------------------------------------------
# 1. Default controller: full driver, PRP, bounds, alignment, MDTS, NSID and
#    SimpleFS-on-NVMe coverage. The image is prefilled so the save/restore
#    contract is verified for bytes outside the declared scratch region.
# ---------------------------------------------------------------------------
run_case default 64M "" prefill
[ "$CASE_RC" -eq 0 ] || fail "default NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"

check_marker "$LOG" 'RBOS_L4_PCI_SCAN_OK' 'PCI enumeration marker missing'
check_marker "$LOG" 'RBOS_L4_NVME_DRIVER_OK' 'NVMe controller did not initialize'
check_marker "$LOG" 'RBOS_L4_NVME_MDTS_OK' 'NVMe MDTS was not parsed'
check_marker "$LOG" 'RBOS_L4_NVME_LIMITS_OK MPSMIN=0 PAGE_SIZE=1000' 'NVMe MPS/MDTS limits were not derived correctly'
check_marker "$LOG" 'RBOS_L4_NVME_LBAFMT_OK' 'NVMe LBA format validation self-test failed'
check_marker "$LOG" 'RBOS_L4_NVME_NLB_OK' 'NVMe NLB clamp/reject self-test failed'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUES_OK' 'NVMe I/O queue pairs were not created'
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NVMe multi-block read/write self-test failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'block layer rejected unaligned multi-sector NVMe I/O'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_SUBPAGE_OK BYTES=200' 'single-page unaligned NVMe block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_ALIGN_OK REJECT=1' 'NVMe unaligned page-straddling buffer was not rejected'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_CLEANUP_OK' 'NVMe failed-queue cleanup leaked SQ/CQ frames'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'NVMe queued command depth self-test failed'
check_marker "$LOG" 'RBOS_L4_NVME_FLUSH_OK' 'NVMe flush command failed'
check_marker "$LOG" 'RBOS_L4_NVME_BOUNDS_OK' 'NVMe public API bounds checks failed'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'NVMe controller self-test marker missing'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_NVME_PRP_FRAG_OK PAGES=3' 'NVMe PRP list did not translate a fragmented buffer'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme' 'SimpleFS did not select the NVMe block backend'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_FORMAT_OK' 'SimpleFS did not format the NVMe namespace'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_WRITE_OK' 'SimpleFS NVMe write failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_READ_OK' 'SimpleFS NVMe read failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS large-file NVMe write/read failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_REMOUNT_OK' 'SimpleFS large-file NVMe remount failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LIST_OK' 'SimpleFS NVMe directory listing failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS NVMe fresh mount marker missing'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'NVMe driver reported a failure'

check_regex "$LOG" 'RBOS_L4_NVME_QUEUES_OK.*QUEUES=[1-9a-f].*QSIZE=' 'NVMe queue marker missing queue count or queue size'
check_regex "$LOG" 'RBOS_L4_NVME_READWRITE_OK.*BLOCKS=[1-9a-f].*CHECKSUM=[0-9a-f]+' 'NVMe read/write marker missing block count or checksum'
check_regex "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK.*DEPTH=[1-9a-f].*CHECKSUM=[0-9a-f]+' 'NVMe queue depth marker missing depth or checksum'
check_regex "$LOG" 'RBOS_L4_NVME_OK.*NSZE=[0-9a-f]+.*SECTOR=[0-9a-f]+.*CHECKSUM=[0-9a-f]+.*NSID=[1-9a-f].*QUEUES=[1-9a-f].*DEPTH=[1-9a-f].*MAX_XFER=[1-9a-f]' 'NVMe marker missing namespace, sector, checksum, NSID, queue, depth or transfer fields'

verify_region "$CASE_IMG" $((16 * 1024 * 1024)) $((64 * 1024)) 'NVMe selftest modified an unrelated low region'
verify_region "$CASE_IMG" $((32 * 1024 * 1024 - 128 * 1024)) $((256 * 1024)) 'NVMe selftest did not restore its scratch region'
verify_region "$CASE_IMG" $((48 * 1024 * 1024)) $((64 * 1024)) 'NVMe selftest modified an unrelated high region'

# ---------------------------------------------------------------------------
# 2. MDTS=1 (8 KiB maximum transfer): the 16 KiB self-test must be split into
#    controller-sized chunks instead of failing.
# ---------------------------------------------------------------------------
run_case mdts 64M "mdts=1"
[ "$CASE_RC" -eq 0 ] || fail "MDTS=1 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_MDTS_OK MDTS=1 MAX_BYTES=2000' 'NVMe MDTS=1 was not applied'
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NVMe MDTS=1 chunked read/write failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe MDTS=1 unaligned block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_SUBPAGE_OK BYTES=200' 'NVMe MDTS=1 single-page unaligned I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'NVMe MDTS=1 queue depth test failed'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'NVMe MDTS=1 self-test marker missing'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe MDTS=1 self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS MDTS=1 large-file round trip failed'
check_regex "$LOG" 'RBOS_L4_NVME_OK.*MAX_XFER=2000' 'NVMe MDTS=1 transfer limit missing from final marker'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'NVMe MDTS=1 reported a failure'

# ---------------------------------------------------------------------------
# 2b. MDTS too small for the reported logical sector size: the namespace is
#     unusable, so the driver must degrade cleanly instead of taking down the
#     rest of the boot through SimpleFS.
# ---------------------------------------------------------------------------
run_case mdts_bad 64M "mdts=1,logical_block_size=65536,physical_block_size=65536"
[ "$CASE_RC" -eq 0 ] || fail "bad-MDTS NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_FAIL mdts' 'bad-MDTS controller was not rejected with mdts'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'bad-MDTS controller should skip SimpleFS'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after bad-MDTS selftest'
reject_marker "$LOG" 'RBOS_L5_FAIL' 'bad-MDTS controller failed the filesystem layer'
reject_marker "$LOG" 'RBOS_L5_SELFTEST_FAIL' 'bad-MDTS controller failed the boot selftest'
reject_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme' 'bad-MDTS controller remained exposed to the block layer'

# ---------------------------------------------------------------------------
# 3. Small submission queue (MQES=1 and MQES=3): never submit more commands
#    than the ring can hold.
# ---------------------------------------------------------------------------
run_case mqes1 64M "mqes=1"
[ "$CASE_RC" -eq 0 ] || fail "MQES=1 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_QUEUES_OK' 'MQES=1 queue setup failed'
check_regex "$LOG" 'RBOS_L4_NVME_QUEUES_OK.*QSIZE=2' 'MQES=1 queue size was not honored'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'MQES=1 queue depth test failed'
check_regex "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK.*DEPTH=2' 'MQES=1 queue depth was not clamped to the ring size'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'MQES=1 self-test marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'MQES=1 reported a failure'

run_case mqes3 64M "mqes=3"
[ "$CASE_RC" -eq 0 ] || fail "MQES=3 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'MQES=3 queue depth test failed'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'MQES=3 self-test marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'MQES=3 reported a failure'

# ---------------------------------------------------------------------------
# 3b. Partial I/O queue creation (max_ioqpairs=1 and 2): the driver must keep
#     working with fewer queue pairs than it requests.
# ---------------------------------------------------------------------------
run_case maxio1 64M "max_ioqpairs=1"
[ "$CASE_RC" -eq 0 ] || fail "max_ioqpairs=1 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_QUEUES_OK' 'max_ioqpairs=1 queue setup failed'
check_regex "$LOG" 'RBOS_L4_NVME_QUEUES_OK.*QUEUES=1' 'max_ioqpairs=1 was not honored'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_PARTIAL' 'partial I/O queue creation was not reported'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'max_ioqpairs=1 queue depth test failed'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'max_ioqpairs=1 self-test marker missing'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'max_ioqpairs=1 self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'max_ioqpairs=1 SimpleFS boot failed'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'max_ioqpairs=1 reported a failure'

run_case maxio2 64M "max_ioqpairs=2"
[ "$CASE_RC" -eq 0 ] || fail "max_ioqpairs=2 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_QUEUES_OK' 'max_ioqpairs=2 queue setup failed'
check_regex "$LOG" 'RBOS_L4_NVME_QUEUES_OK.*QUEUES=2' 'max_ioqpairs=2 was not honored'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_PARTIAL' 'partial I/O queue creation was not reported'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'max_ioqpairs=2 queue depth test failed'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'max_ioqpairs=2 self-test marker missing'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'max_ioqpairs=2 self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'max_ioqpairs=2 SimpleFS boot failed'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'max_ioqpairs=2 reported a failure'

# ---------------------------------------------------------------------------
# 4. Non-512-byte logical sectors (4 KiB): regression coverage for sector size
#    discovery and the block-layer translation used by SimpleFS.
# ---------------------------------------------------------------------------
run_case sector4k 64M "logical_block_size=4096,physical_block_size=4096"
[ "$CASE_RC" -eq 0 ] || fail "4 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*SECTOR=1000' 'NVMe 4 KiB sector size was not discovered'
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NVMe 4 KiB sector read/write failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe 4 KiB unaligned block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_CROSS_OK BYTES=1200 SECTOR=1000' 'NVMe 4 KiB cross-device-sector RMW failed'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe 4 KiB self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme SECTOR=1000' 'SimpleFS did not use 4 KiB NVMe sectors'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_FORMAT_OK' 'SimpleFS 4 KiB NVMe format failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS 4 KiB large-file round trip failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS 4 KiB NVMe mount marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' '4 KiB sector NVMe reported a failure'

# ---------------------------------------------------------------------------
# 4a. Sub-page logical sectors (1 KiB and 2 KiB): these drive the block-layer
#     emulated read/modify/write path and must round-trip cleanly through
#     SimpleFS without leaking frames.
# ---------------------------------------------------------------------------
run_case sector1k 64M "logical_block_size=1024,physical_block_size=1024"
[ "$CASE_RC" -eq 0 ] || fail "1 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*SECTOR=400' 'NVMe 1 KiB sector size was not discovered'
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NVMe 1 KiB sector read/write failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe 1 KiB emulated block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_SUBPAGE_OK BYTES=200' 'NVMe 1 KiB sub-page block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_CROSS_OK BYTES=600 SECTOR=400' 'NVMe 1 KiB cross-device-sector RMW failed'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe 1 KiB self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme SECTOR=400' 'SimpleFS did not use 1 KiB NVMe sectors'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_FORMAT_OK' 'SimpleFS 1 KiB NVMe format failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS 1 KiB large-file round trip failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS 1 KiB NVMe mount marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' '1 KiB sector NVMe reported a failure'

run_case sector2k 64M "logical_block_size=2048,physical_block_size=2048"
[ "$CASE_RC" -eq 0 ] || fail "2 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*SECTOR=800' 'NVMe 2 KiB sector size was not discovered'
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NVMe 2 KiB sector read/write failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe 2 KiB emulated block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_SUBPAGE_OK BYTES=200' 'NVMe 2 KiB sub-page block I/O failed'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_CROSS_OK BYTES=a00 SECTOR=800' 'NVMe 2 KiB cross-device-sector RMW failed'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe 2 KiB self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme SECTOR=800' 'SimpleFS did not use 2 KiB NVMe sectors'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_FORMAT_OK' 'SimpleFS 2 KiB NVMe format failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS 2 KiB large-file round trip failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS 2 KiB NVMe mount marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' '2 KiB sector NVMe reported a failure'

# ---------------------------------------------------------------------------
# 4b. Larger logical sectors (8 KiB, 16 KiB and 64 KiB): queue-depth and
#     large-file paths must not leak frames or compute a zero transfer limit.
# ---------------------------------------------------------------------------
run_case sector8k 64M "logical_block_size=8192,physical_block_size=8192"
[ "$CASE_RC" -eq 0 ] || fail "8 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*SECTOR=2000' 'NVMe 8 KiB sector size was not discovered'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe 8 KiB self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe 8 KiB unaligned block I/O failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme SECTOR=2000' 'SimpleFS did not use 8 KiB NVMe sectors'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS 8 KiB large-file round trip failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS 8 KiB NVMe mount marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' '8 KiB sector NVMe reported a failure'

run_case sector16k 64M "logical_block_size=16384,physical_block_size=16384"
[ "$CASE_RC" -eq 0 ] || fail "16 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*SECTOR=4000' 'NVMe 16 KiB sector size was not discovered'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe 16 KiB self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe 16 KiB unaligned block I/O failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme SECTOR=4000' 'SimpleFS did not use 16 KiB NVMe sectors'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS 16 KiB large-file round trip failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS 16 KiB NVMe mount marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' '16 KiB sector NVMe reported a failure'

run_case sector64k 64M "logical_block_size=65536,physical_block_size=65536"
[ "$CASE_RC" -eq 0 ] || fail "64 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*SECTOR=10000' 'NVMe 64 KiB sector size was not discovered'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NVMe 64 KiB self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000' 'NVMe 64 KiB unaligned block I/O failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=nvme SECTOR=10000' 'SimpleFS did not use 64 KiB NVMe sectors'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_LARGE_OK FRESH=1' 'SimpleFS 64 KiB large-file round trip failed'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_OK FRESH=1' 'SimpleFS 64 KiB NVMe mount marker missing'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' '64 KiB sector NVMe reported a failure'

# ---------------------------------------------------------------------------
# 4c. Unsupported logical sector size (128 KiB): the namespace must be rejected
#     at LBA-format validation and simply not expose a block device.
# ---------------------------------------------------------------------------
run_case sector128k 64M "logical_block_size=131072,physical_block_size=131072"
[ "$CASE_RC" -eq 0 ] || fail "128 KiB sector NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_FAIL lba_format' '128 KiB sector NVMe was not rejected at LBA-format validation'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' '128 KiB sector NVMe should skip SimpleFS'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after 128 KiB sector rejection'
reject_marker "$LOG" 'RBOS_L5_FAIL' '128 KiB sector NVMe failed the filesystem layer'
reject_marker "$LOG" 'RBOS_L5_SELFTEST_FAIL' '128 KiB sector NVMe failed the boot selftest'

# ---------------------------------------------------------------------------
# 5. Tiny namespace: the optional queue-depth subtest no longer fits, so it
#    must be skipped while the namespace stays usable. The prefilled image must
#    still be restored rather than corrupted.
# ---------------------------------------------------------------------------
run_case tiny 4096 "" prefill
[ "$CASE_RC" -eq 0 ] || fail "tiny namespace NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'tiny namespace read/write did not complete'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_SKIP' 'tiny namespace did not skip the queue-depth subtest'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'tiny namespace was incorrectly marked unusable'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'tiny namespace self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after tiny namespace selftest'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'tiny namespace reported a driver failure'
verify_region "$CASE_IMG" 0 4096 'tiny namespace selftest did not restore prefilled data'

# ---------------------------------------------------------------------------
# 5a. Depth-scratch cutoff boundaries: NSZE=1 and NSZE=2 skip the optional
#     queue-depth test but remain usable; an NSZE of exactly blocks+depth still
#     runs it.
# ---------------------------------------------------------------------------
run_case nsze1 512 ""
[ "$CASE_RC" -eq 0 ] || fail "NSZE=1 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NSZE=1 read/write did not complete'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_SKIP' 'NSZE=1 did not skip the queue-depth subtest'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'NSZE=1 was incorrectly marked unusable'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NSZE=1 self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after NSZE=1 selftest'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'NSZE=1 reported a driver failure'

run_case nsze2 1024 ""
[ "$CASE_RC" -eq 0 ] || fail "NSZE=2 NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_READWRITE_OK' 'NSZE=2 read/write did not complete'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_SKIP' 'NSZE=2 did not skip the queue-depth subtest'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'NSZE=2 was incorrectly marked unusable'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'NSZE=2 self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after NSZE=2 selftest'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'NSZE=2 reported a driver failure'

run_case depth_boundary 32768 "logical_block_size=4096,physical_block_size=4096"
[ "$CASE_RC" -eq 0 ] || fail "depth-boundary NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_regex "$LOG" 'RBOS_L4_NVME_OK.*NSZE=8 SECTOR=1000' 'depth-boundary namespace was not parsed'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_OK' 'depth-boundary queue-depth test did not run'
reject_marker "$LOG" 'RBOS_L4_NVME_QUEUE_DEPTH_SKIP' 'depth-boundary queue-depth test was skipped'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'depth-boundary self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after depth-boundary selftest'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'depth-boundary reported a driver failure'

# ---------------------------------------------------------------------------
# 5aa. Post-queue failure cleanup: a read-only namespace lets the controller,
#      namespace and I/O queues come up, then fails the first write. The selftest
#      must release all I/O-queue frames on the failure path.
# ---------------------------------------------------------------------------
run_case_readonly readonly 64M ""
[ "$CASE_RC" -eq 0 ] || fail "read-only NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_QUEUES_OK' 'read-only controller did not create I/O queues'
check_marker "$LOG" 'RBOS_L4_NVME_FAIL write' 'read-only controller did not fail at the write stage'
check_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_OK' 'read-only failure path leaked I/O-queue frames'
reject_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_FAIL' 'read-only failure path reported a frame deficit'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'failed NVMe namespace should skip SimpleFS'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after read-only NVMe failure'

# ---------------------------------------------------------------------------
# 5ab. Fault-injected I/O failures: the driver must quarantine a queue with
#      outstanding commands, release every frame (including admin/MMIO), and
#      refuse to submit any restore/flush I/O after the failure.
# ---------------------------------------------------------------------------
run_case depth_fault 64M "" "" FAULTDEPTH
[ "$CASE_RC" -eq 0 ] || fail "queue-depth fault NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_DEPTH_ABORT_OK' 'queue-depth fault did not quarantine the live queue'
check_marker "$LOG" 'RBOS_L4_NVME_RESTORE_SKIP DIRTY=1' 'queue-depth fault attempted scratch restore on a dirty queue'
check_marker "$LOG" 'RBOS_L4_NVME_FAIL queue_depth' 'queue-depth fault was not reported at the queue_depth stage'
check_marker "$LOG" 'RBOS_L4_NVME_NO_POST_FAIL_IO_OK' 'queue-depth fault submitted I/O after failing'
reject_marker "$LOG" 'RBOS_L4_NVME_NO_POST_FAIL_IO_FAIL' 'queue-depth fault submitted post-failure I/O'
check_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_OK' 'queue-depth fault leaked admin/queue/MMIO frames'
reject_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_FAIL' 'queue-depth fault reported a frame deficit'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'failed queue-depth namespace should skip SimpleFS'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after queue-depth fault'

run_case abort_fault 64M "" "" FAULTABORT
[ "$CASE_RC" -eq 0 ] || fail "abort-fault NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_ABORT_FATAL_OK' 'fatal DELETE_SQ error did not disable the controller'
check_marker "$LOG" 'RBOS_L4_NVME_FAIL abort_fatal' 'abort fault was not reported at the abort_fatal stage'
check_marker "$LOG" 'RBOS_L4_NVME_NO_POST_FAIL_IO_OK' 'abort fault submitted I/O after failing'
reject_marker "$LOG" 'RBOS_L4_NVME_NO_POST_FAIL_IO_FAIL' 'abort fault submitted post-failure I/O'
check_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_OK' 'abort fault leaked admin/queue/MMIO frames'
reject_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_FAIL' 'abort fault reported a frame deficit'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'failed abort namespace should skip SimpleFS'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after abort fault'

run_case probe_fault 64M "" "" FAULTPROBE
[ "$CASE_RC" -eq 0 ] || fail "probe-fault NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_PROBE_CLEANUP_OK' 'probe failure leaked the admin queue or MMIO mapping'
reject_marker "$LOG" 'RBOS_L4_NVME_PROBE_CLEANUP_FAIL' 'probe failure reported a frame deficit'
check_marker "$LOG" 'RBOS_L4_NVME_FAIL probe_fault' 'probe fault was not reported at the probe_fault stage'
check_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_OK' 'probe fault leaked frames during final teardown'
reject_marker "$LOG" 'RBOS_L4_NVME_CLEANUP_FAIL' 'probe fault reported a frame deficit during final teardown'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'failed probe namespace should skip SimpleFS'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'boot did not continue after probe fault'

# ---------------------------------------------------------------------------
# 5b. Zero-length namespace backing file: a valid controller with NSZE=0 must
#     be rejected as namespace_empty without exposing it to the block layer.
# ---------------------------------------------------------------------------
run_case empty 0 ""
[ "$CASE_RC" -eq 0 ] || fail "zero-length namespace NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_FAIL namespace_empty' 'zero-length NVMe namespace was not rejected cleanly'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'SimpleFS should be absent with a zero-length namespace'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'zero-length namespace boot marker missing'
reject_marker "$LOG" 'RBOS_L5_FAIL' 'zero-length namespace failed the filesystem layer'
reject_marker "$LOG" 'RBOS_L5_SELFTEST_FAIL' 'zero-length namespace failed the boot selftest'

# ---------------------------------------------------------------------------
# 6. Empty namespace: a controller with no usable namespace must fail cleanly
#    and leave the rest of the boot intact.
# ---------------------------------------------------------------------------
run_no_namespace
[ "$CASE_RC" -eq 0 ] || fail "empty-namespace NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_FAIL no_namespace' 'empty NVMe namespace was not rejected cleanly'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'SimpleFS should be absent with an empty namespace'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'empty-namespace boot marker missing'

# ---------------------------------------------------------------------------
# 6a. Mixed controllers: with a co-present virtio-blk disk, the NVMe selftest
#     must stay on the NVMe backend. Its scratch region on the virtio disk must
#     remain byte-identical to the prefill (no silent cross-device writes).
# ---------------------------------------------------------------------------
run_mixed_case mixed
[ "$CASE_RC" -eq 0 ] || fail "mixed-controller NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_VIRTIO_BLK_OK' 'virtio-blk did not initialize in the mixed case'
check_marker "$LOG" 'RBOS_L4_NVME_OK' 'NVMe did not initialize in the mixed case'
check_marker "$LOG" 'RBOS_L4_NVME_QUEUE_CLEANUP_OK' 'mixed-case NVMe queue cleanup failed'
check_marker "$LOG" 'RBOS_L4_NVME_LEAK_OK' 'mixed-case NVMe self-test leaked physical frames'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_BACKEND=virtio-blk' 'SimpleFS did not stay on virtio-blk in the mixed case'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'mixed-controller boot reported an NVMe failure'

MIX_NVME_SECTORS=$((64 * 1024 * 1024 / 512))
MIX_BLOCKS=$((16 * 1024 / 512))
MIX_SCRATCH=$((MIX_NVME_SECTORS / 2 - MIX_BLOCKS / 2))
MIX_OFFSET=$((MIX_SCRATCH * 512))
verify_region "$VIRT_IMG" "$MIX_OFFSET" $((MIX_BLOCKS * 512)) \
    'NVMe selftest wrote through the generic block layer to the virtio disk'
verify_region "$CASE_IMG" "$MIX_OFFSET" $(((MIX_BLOCKS + 4) * 512)) \
    'mixed-case NVMe selftest did not restore its scratch region'

# ---------------------------------------------------------------------------
# 7. No NVMe controller: the driver must be absent and boot must still finish.
# ---------------------------------------------------------------------------
run_no_nvme
[ "$CASE_RC" -eq 0 ] || fail "no-NVMe boot exited with status $CASE_RC"
LOG="$CASE_LOG"
check_marker "$LOG" 'RBOS_L4_NVME_ABSENT' 'NVMe absence was not reported'
check_marker "$LOG" 'RBOS_L4_BOOT_OK' 'no-NVMe boot marker missing'
check_marker "$LOG" 'RBOS_L5_SIMPLEFS_ABSENT' 'SimpleFS should be absent without a block device'
reject_marker "$LOG" 'RBOS_L4_NVME_FAIL' 'no-NVMe boot reported a driver failure'

echo "[PASS] nvme-disk: NVMe init, MPS/MDTS limits, MDTS chunking, PRP translation/rejection, API bounds, NSID selection, non-destructive scratch restore, queue-depth clamping/skip boundaries, partial queues, post-queue failure cleanup, admin/MMIO and fatal-abort teardown, queue-depth fault quarantine, mixed virtio+NVMe backends, 1-64 KiB sectors, single-page, spanning and cross-device-sector RMW block I/O, frame-leak checks, large SimpleFS files, tiny/empty/no-device handling verified in headless QEMU"
