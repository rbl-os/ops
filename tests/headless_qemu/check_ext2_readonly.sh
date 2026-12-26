#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}
command -v mke2fs >/dev/null 2>&1 || {
    echo "[FAIL] mke2fs not found on PATH (required to build the Ext2 fixture)" >&2
    exit 1
}
command -v debugfs >/dev/null 2>&1 || {
    echo "[FAIL] debugfs not found on PATH (required to populate the Ext2 fixture)" >&2
    exit 1
}

make iso

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

IMG="$WORK/rbos-ext2.img"
LOG="$WORK/qemu.log"
EXT4_LOG="$WORK/qemu-ext4.log"
MOTD="$WORK/motd"
NESTED="$WORK/data.txt"
INDIRECT="$WORK/indirect.bin"
DOUBLE="$WORK/double.bin"
HOLE="$WORK/hole.bin"
TRIPLE="$WORK/triple.bin"
BADBLOCK="$WORK/badblock.bin"
EMPTY="$WORK/empty.txt"
SEED="$WORK/seed.txt"
UNICODE="caf"$'\303\251'".txt"

debugfs_run() {
    local description="$1"
    shift
    local output

    if ! output="$(debugfs -w "$@" "$IMG" 2>&1)"; then
        echo "[FAIL] debugfs $description failed" >&2
        printf '%s\n' "$output" >&2
        exit 1
    fi
    if printf '%s\n' "$output" |
        grep -qiE 'No such|not found|while opening|Invalid|failed|error'; then
        echo "[FAIL] debugfs $description reported an error" >&2
        printf '%s\n' "$output" >&2
        exit 1
    fi
}

truncate -s 80M "$IMG"
mke2fs -q -t ext2 -F -b 1024 -I 128 "$IMG" >/dev/null 2>&1

printf 'Redblue Sovereign OS Ext2 read-only mount\n' >"$MOTD"
printf 'nested ext2 dcache payload\n' >"$NESTED"
printf 'hello\n' >"$SEED"
: >"$EMPTY"
python3 - "$INDIRECT" "$DOUBLE" "$HOLE" "$BADBLOCK" <<'PY'
import sys

def pattern(count):
    return bytes(((index * 31 + (index >> 7) * 13 + 0x5A) & 0xFF)
                 for index in range(count))

for path, size in ((sys.argv[1], 32 * 1024),
                   (sys.argv[2], 300 * 1024),
                   (sys.argv[3], 4 * 1024),
                   (sys.argv[4], 2 * 1024)):
    with open(path, 'wb') as output:
        output.write(pattern(size))
PY

for directory in /etc /usr /usr/share /usr/share/rbos /var /var/lib \
    /var/lib/rbos /bad /badrec /loop /inject /large /skipdir; do
    debugfs_run "mkdir $directory" -R "mkdir $directory"
done
debugfs_run "write /etc/motd" -R "write $MOTD /etc/motd"
debugfs_run "write nested data" -R "write $NESTED /usr/share/rbos/data.txt"
debugfs_run "write indirect file" \
    -R "write $INDIRECT /var/lib/rbos/indirect.bin"
debugfs_run "write double-indirect file" \
    -R "write $DOUBLE /var/lib/rbos/double.bin"
debugfs_run "write hole file" -R "write $HOLE /var/lib/rbos/hole.bin"
debugfs_run "write bad-block file" -R "write $BADBLOCK /badblock.bin"
debugfs_run "write triple-indirect file" \
    -R "write $SEED /var/lib/rbos/triple.bin"
debugfs_run "write bad ok1" -R "write $SEED /bad/ok1.txt"
debugfs_run "write bad ok2" -R "write $SEED /bad/ok2.txt"
debugfs_run "write badrec file" -R "write $SEED /badrec/ok.txt"
debugfs_run "write loop file" -R "write $SEED /loop/file.txt"
debugfs_run "write loop alias" -R "write $SEED /loop/self"
debugfs_run "write injected name" -R "write $SEED /inject/evil"
debugfs_run "write empty file" -R "write $EMPTY /etc/empty"
debugfs_run "write unicode file" -R "write $MOTD /etc/$UNICODE"
debugfs_run "create symlink" -R "symlink /link /etc/motd"
debugfs_run "create fifo" -R "mknod fifo p"

{
    for index in $(seq 0 2999); do
        printf 'write %s /large/file%04d\n' "$SEED" "$index"
    done
} >"$WORK/large.debugfs"
debugfs_run "populate large directory" -f "$WORK/large.debugfs"

{
    for index in $(seq 0 199); do
        printf 'write %s /skipdir/file%04d\n' "$SEED" "$index"
    done
} >"$WORK/skipdir.debugfs"
debugfs_run "populate skip directory" -f "$WORK/skipdir.debugfs"

debugfs_run "punch hole block" -R "punch /var/lib/rbos/hole.bin 1 1"

TRIPLE_BLOCKS="$(debugfs -R "ffb 4" "$IMG" 2>/dev/null |
    sed -n 's/^Free blocks found: //p')"
if [ "$(wc -w <<<"$TRIPLE_BLOCKS")" -ne 4 ]; then
    echo "[FAIL] could not reserve four free blocks for triple indirect fixture" >&2
    exit 1
fi
# shellcheck disable=SC2086
set -- $TRIPLE_BLOCKS
python3 - "$IMG" "$1" "$2" "$3" "$4" <<'PY'
import struct
import sys

path, b0, b1, b2, b3 = sys.argv[1], *map(int, sys.argv[2:6])

with open(path, 'r+b') as image:
    image.seek(1024)
    superblock = image.read(1024)

    blocks_count = struct.unpack_from('<I', superblock, 4)[0]
    first_data_block = struct.unpack_from('<I', superblock, 20)[0]
    log_block_size = struct.unpack_from('<I', superblock, 24)[0]
    blocks_per_group = struct.unpack_from('<I', superblock, 32)[0]
    inodes_per_group = struct.unpack_from('<I', superblock, 40)[0]
    rev_level = struct.unpack_from('<I', superblock, 76)[0]
    inode_size = struct.unpack_from('<H', superblock, 88)[0]
    block_size = 1024 << log_block_size
    if rev_level == 0:
        inode_size = 128

    groups = (blocks_count - first_data_block + blocks_per_group - 1) // \
        blocks_per_group

    image.seek((first_data_block + 1) * block_size)
    descriptors = image.read(groups * 32)

    def inode_offset(inode_no):
        group = (inode_no - 1) // inodes_per_group
        index = (inode_no - 1) % inodes_per_group
        table = struct.unpack_from('<I', descriptors, group * 32 + 8)[0]
        return table * block_size + index * inode_size

    def read_inode(inode_no):
        image.seek(inode_offset(inode_no))
        return bytearray(image.read(inode_size))

    def write_inode(inode_no, inode):
        image.seek(inode_offset(inode_no))
        image.write(inode)

    def direct_block(inode, logical):
        if logical < 12:
            return struct.unpack_from('<I', inode, 40 + logical * 4)[0]
        return None

    def find_entry(directory_inode, wanted):
        inode = read_inode(directory_inode)
        size = struct.unpack_from('<I', inode, 4)[0]
        block_count = (size + block_size - 1) // block_size
        for logical in range(block_count):
            physical = direct_block(inode, logical)
            if physical is None or physical == 0:
                continue
            image.seek(physical * block_size)
            block = bytearray(image.read(block_size))
            offset = 0
            while offset + 8 <= block_size:
                inode_no, rec_len, name_len, _ = struct.unpack_from(
                    '<IHBB', block, offset)
                if rec_len == 0:
                    break
                name = bytes(block[offset + 8:offset + 8 + name_len])
                if name == wanted:
                    return physical, offset, block, inode_no
                offset += rec_len
        return None

    def resolve(path):
        inode_no = 2
        for component in path.strip('/').split('/'):
            if component == '':
                continue
            found = find_entry(inode_no, component.encode())
            if found is None:
                raise SystemExit(f'fixture path not found: {path}')
            inode_no = found[3]
        return inode_no

    found = find_entry(resolve('/bad'), b'ok1.txt')
    if found is None:
        raise SystemExit('bad fixture entry missing')
    physical, offset, block, _ = found
    block[offset + 6] = 255
    image.seek(physical * block_size)
    image.write(block)

    found = find_entry(resolve('/badrec'), b'ok.txt')
    if found is None:
        raise SystemExit('badrec fixture entry missing')
    physical, offset, block, _ = found
    struct.pack_into('<H', block, offset + 4, 1)
    image.seek(physical * block_size)
    image.write(block)

    found = find_entry(resolve('/loop'), b'self')
    if found is None:
        raise SystemExit('loop fixture entry missing')
    physical, offset, block, _ = found
    struct.pack_into('<I', block, offset, 2)
    image.seek(physical * block_size)
    image.write(block)

    found = find_entry(resolve('/inject'), b'evil')
    if found is None:
        raise SystemExit('inject fixture entry missing')
    physical, offset, block, _ = found
    block[offset + 8:offset + 12] = b'e\nvi'
    image.seek(physical * block_size)
    image.write(block)

    badblock_inode_no = resolve('/badblock.bin')
    badblock = read_inode(badblock_inode_no)
    struct.pack_into('<I', badblock, 40 + 1 * 4, blocks_count)
    write_inode(badblock_inode_no, badblock)

    skip_inode_no = resolve('/skipdir')
    skip = read_inode(skip_inode_no)
    struct.pack_into('<I', skip, 40 + 1 * 4, blocks_count)
    write_inode(skip_inode_no, skip)

    triple_inode_no = resolve('/var/lib/rbos/triple.bin')
    triple = read_inode(triple_inode_no)
    struct.pack_into('<I', triple, 4, 67399680)
    struct.pack_into('<I', triple, 40 + 14 * 4, b0)
    write_inode(triple_inode_no, triple)

    def write_block(number, pointers):
        block = bytearray(block_size)
        for index, pointer in enumerate(pointers):
            struct.pack_into('<I', block, index * 4, pointer)
        image.seek(number * block_size)
        image.write(block)

    write_block(b0, [b1] + [0] * (block_size // 4 - 1))
    write_block(b1, [b2])
    write_block(b2, [b3])
    pattern = bytes(((index * 31 + (index >> 7) * 13 + 0x5A) & 0xFF)
                    for index in range(block_size))
    image.seek(b3 * block_size)
    image.write(pattern)
PY

BEFORE="$(sha256sum "$IMG" | cut -d' ' -f1)"

set +e
timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
    -no-reboot \
    -drive file="$IMG",if=none,id=rbd0,format=raw \
    -device virtio-blk-pci,drive=rbd0 >"$LOG" 2>&1
QEMU_RC=$?
set -e

AFTER="$(sha256sum "$IMG" | cut -d' ' -f1)"

fail_log() {
    echo "[FAIL] $*" >&2
    cat "$LOG" >&2
    exit 1
}

require_marker() {
    local marker="$1"
    local description="$2"

    grep -qF -- "$marker" "$LOG" ||
        fail_log "$description ($marker missing)"
}

require_regex() {
    local pattern="$1"
    local description="$2"

    grep -Eq -- "$pattern" "$LOG" ||
        fail_log "$description (pattern '$pattern' missing)"
}

forbid_marker() {
    local marker="$1"
    local description="$2"

    if grep -qF -- "$marker" "$LOG"; then
        fail_log "$description ($marker present)"
    fi
}

require_marker 'RBOS_L5_EXT2_MOUNT_OK READONLY=1' 'Ext2 read-only mount did not complete'
require_regex 'RBOS_L5_EXT2_MOUNT_OK.*BLOCK_SIZE=400.*INODES=[1-9a-f].*GROUPS=[1-9a-f]' 'Ext2 mount marker is missing superblock geometry'
require_marker 'RBOS_L5_EXT2_ENTRY /etc ' 'Ext2 root listing did not include /etc'
require_marker 'RBOS_L5_EXT2_ENTRY /usr ' 'Ext2 root listing did not include /usr'
require_marker 'RBOS_L5_EXT2_ENTRY /var ' 'Ext2 root listing did not include /var'
require_regex 'RBOS_L5_EXT2_ENTRY /bad ' 'Ext2 root listing did not include /bad'
require_regex 'RBOS_L5_EXT2_ENTRY /loop ' 'Ext2 root listing did not include /loop'
require_regex 'RBOS_L5_EXT2_READ_OK PATH=/etc/motd SIZE=2a CHECKSUM=[0-9a-f]+' 'Ext2 file read marker is missing /etc/motd size or checksum'
require_marker 'RBOS_L5_EXT2_DCACHE_OK' 'Ext2 VFS dcache integration was not exercised'
require_regex 'RBOS_L5_EXT2_DCACHE_OK.*MISSES=[1-9a-f].*SCANS=[1-9a-f].*INODES=[1-9a-f].*CACHED=[1-9a-f]' 'Ext2 dcache marker is missing cache statistics'
require_regex 'RBOS_L5_EXT2_NESTED_OK PATH=/usr/share/rbos/data.txt SIZE=1b CHECKSUM=[0-9a-f]+' 'Ext2 nested file read failed'
require_regex 'RBOS_L5_EXT2_INDIRECT_OK SIZE=8000 CHECKSUM=[0-9a-f]+' 'Ext2 indirect-block file read failed'
require_regex 'RBOS_L5_EXT2_OFFSET_OK PATH=indirect.bin OFFSET=3e8 SIZE=bb8' 'Ext2 non-zero/cross-block read failed'
require_regex 'RBOS_L5_EXT2_DOUBLE_INDIRECT_OK SIZE=4b000' 'Ext2 double-indirect read failed'
require_regex 'RBOS_L5_EXT2_TRIPLE_INDIRECT_OK BLOCK=1010c' 'Ext2 triple-indirect read failed'
require_regex 'RBOS_L5_EXT2_HOLE_OK SIZE=1000' 'Ext2 sparse-hole read failed'
require_marker 'RBOS_L5_EXT2_EOF_OK' 'Ext2 EOF/read-past-EOF handling failed'
require_regex 'RBOS_L5_EXT2_LARGE_CAP ENTRIES=400' 'Ext2 large-directory entry cap was not enforced exactly'
require_regex 'RBOS_L5_EXT2_SKIP_RETRY BLOCKS=[2-9a-f][0-9a-f]* INCOMPLETE=[1-9a-f][0-9a-f]*' 'Ext2 failed-directory-block skip was not retried'
require_marker 'RBOS_L5_EXT2_SPECIAL_SKIPPED SYMLINK=0 FIFO=0' 'Ext2 exposed an unsupported symlink/FIFO entry'
require_marker 'RBOS_L5_EXT2_EMPTY_OK' 'Ext2 zero-length file read failed'
require_marker 'RBOS_L5_EXT2_UNICODE_OK' 'Ext2 non-ASCII file name handling failed'
require_marker 'RBOS_L5_EXT2_BADBLOCK_HOLE_OK' 'Ext2 invalid block pointer was not treated as a hole'
require_regex 'RBOS_L5_EXT2_HARDENING_OK SKIPPED=[1-9a-f].*TRUNCATED=[1-9a-f].*BLOCKS_SKIPPED=[1-9a-f].*LARGE_ENTRIES=400.*SPECIAL=[1-9a-f].*INCOMPLETE=[1-9a-f].*' 'Ext2 malformed-directory/cycle/large-directory hardening failed'
require_marker 'RBOS_L5_EXT2_READONLY_OK WRITE=0 UNLINK=0 CREATE=0' 'Ext2 mount accepted a mutating VFS operation'
require_regex 'RBOS_L5_EXT2_OK.*INODE_LOADS=[1-9a-f].*BYTES_READ=[1-9a-f].*SKIPPED=[1-9a-f].*TRUNCATED=[1-9a-f].*' 'Ext2 summary marker is missing inode/read/hardening counters'
require_marker 'RBOS_L5_SIMPLEFS_SKIP_EXT2' 'SimpleFS was not skipped after mounting Ext2'
require_marker 'RBOS_L5_BOOT_OK' 'Layer 5 boot marker missing'
forbid_marker 'RBOS_L5_FAIL' 'Layer 5 filesystem self-test reported a failure'
forbid_marker 'RBOS_L5_SELFTEST_FAIL' 'Layer 5 boot self-test reported a failure'
forbid_marker 'RBOS_L5_EXT2_MOUNT_UNSUPPORTED' 'A valid Ext2 fixture was rejected by the probe/mount path'

if [ "$QEMU_RC" -ne 0 ]; then
    fail_log "QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)"
fi

if [ "$BEFORE" != "$AFTER" ]; then
    fail_log "Ext2 fixture was modified despite being mounted read-only"
fi

# An ext4 image shares the Ext2 superblock magic but uses unsupported
# extent/64-bit features. It must be skipped without aborting boot.
EXT4_IMG="$WORK/rbos-ext4.img"
truncate -s 8M "$EXT4_IMG"
mke2fs -q -t ext4 -F "$EXT4_IMG" >/dev/null 2>&1
set +e
timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
    -no-reboot \
    -drive file="$EXT4_IMG",if=none,id=rbd1,format=raw \
    -device virtio-blk-pci,drive=rbd1 >"$EXT4_LOG" 2>&1
EXT4_RC=$?
set -e
if [ "$EXT4_RC" -ne 0 ]; then
    echo "[FAIL] QEMU ext4-skip run exited with status $EXT4_RC" >&2
    cat "$EXT4_LOG" >&2
    exit 1
fi
grep -qF -- 'RBOS_L5_EXT2_ABSENT' "$EXT4_LOG" || {
    echo "[FAIL] an unsupported ext4 image was not rejected as non-Ext2" >&2
    cat "$EXT4_LOG" >&2
    exit 1
}
grep -qF -- 'RBOS_L5_BOOT_OK' "$EXT4_LOG" || {
    echo "[FAIL] boot did not continue after skipping an ext4 image" >&2
    cat "$EXT4_LOG" >&2
    exit 1
}
if grep -qF -- 'RBOS_L5_SELFTEST_FAIL' "$EXT4_LOG" ||
    grep -qF -- 'RBOS_L5_EXT2_MOUNT_UNSUPPORTED' "$EXT4_LOG"; then
    echo "[FAIL] unsupported ext4 image aborted the Layer 5 self-test" >&2
    cat "$EXT4_LOG" >&2
    exit 1
fi

# A corrupt Ext2 superblock must be treated as "not Ext2" rather than
# aborting boot, and a corrupt group descriptor must degrade to a skipped
# mount instead of failing the whole Layer 5 self-test.
BAD_SB_IMG="$WORK/rbos-bad-sb.img"
BAD_GDT_IMG="$WORK/rbos-bad-gdt.img"
ext4_small() {
    local path="$1"
    truncate -s 8M "$path"
    mke2fs -q -t ext2 -F -b 1024 -I 128 \
        -O ^dir_index,^resize_inode,^64bit,^metadata_csum,^extent,^flex_bg,^uninit_bg \
        "$path" >/dev/null 2>&1
}

ext4_small "$BAD_SB_IMG"
python3 - "$BAD_SB_IMG" <<'PY'
import struct
import sys

with open(sys.argv[1], 'r+b') as image:
    image.seek(1024 + 24)
    image.write(struct.pack('<I', 3))
PY
set +e
timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
    -no-reboot \
    -drive file="$BAD_SB_IMG",if=none,id=rbd2,format=raw \
    -device virtio-blk-pci,drive=rbd2 >"$WORK/qemu-bad-sb.log" 2>&1
BAD_SB_RC=$?
set -e
if [ "$BAD_SB_RC" -ne 0 ]; then
    echo "[FAIL] QEMU malformed-superblock run exited with status $BAD_SB_RC" >&2
    cat "$WORK/qemu-bad-sb.log" >&2
    exit 1
fi
grep -qF -- 'RBOS_L5_EXT2_ABSENT' "$WORK/qemu-bad-sb.log" || {
    echo "[FAIL] malformed Ext2 superblock was not rejected as non-Ext2" >&2
    cat "$WORK/qemu-bad-sb.log" >&2
    exit 1
}
grep -qF -- 'RBOS_L5_BOOT_OK' "$WORK/qemu-bad-sb.log" || {
    echo "[FAIL] boot did not continue after a malformed Ext2 superblock" >&2
    cat "$WORK/qemu-bad-sb.log" >&2
    exit 1
}
if grep -qF -- 'RBOS_L5_SELFTEST_FAIL' "$WORK/qemu-bad-sb.log"; then
    echo "[FAIL] malformed Ext2 superblock aborted the Layer 5 self-test" >&2
    cat "$WORK/qemu-bad-sb.log" >&2
    exit 1
fi

ext4_small "$BAD_GDT_IMG"
python3 - "$BAD_GDT_IMG" <<'PY'
import struct
import sys

with open(sys.argv[1], 'r+b') as image:
    image.seek(1024)
    superblock = image.read(1024)
    first_data_block = struct.unpack_from('<I', superblock, 20)[0]
    log_block_size = struct.unpack_from('<I', superblock, 24)[0]
    block_size = 1024 << log_block_size
    image.seek((first_data_block + 1) * block_size + 8)
    image.write(struct.pack('<I', 0xFFFFFF00))
PY
set +e
timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none \
    -no-reboot \
    -drive file="$BAD_GDT_IMG",if=none,id=rbd3,format=raw \
    -device virtio-blk-pci,drive=rbd3 >"$WORK/qemu-bad-gdt.log" 2>&1
BAD_GDT_RC=$?
set -e
if [ "$BAD_GDT_RC" -ne 0 ]; then
    echo "[FAIL] QEMU malformed-group-descriptor run exited with status $BAD_GDT_RC" >&2
    cat "$WORK/qemu-bad-gdt.log" >&2
    exit 1
fi
grep -qF -- 'RBOS_L5_EXT2_MOUNT_UNSUPPORTED' "$WORK/qemu-bad-gdt.log" || {
    echo "[FAIL] malformed Ext2 group descriptor did not degrade to a skipped mount" >&2
    cat "$WORK/qemu-bad-gdt.log" >&2
    exit 1
}
grep -qF -- 'RBOS_L5_BOOT_OK' "$WORK/qemu-bad-gdt.log" || {
    echo "[FAIL] boot did not continue after a failed Ext2 mount" >&2
    cat "$WORK/qemu-bad-gdt.log" >&2
    exit 1
}
if grep -qF -- 'RBOS_L5_SELFTEST_FAIL' "$WORK/qemu-bad-gdt.log"; then
    echo "[FAIL] a failed Ext2 mount aborted the Layer 5 self-test" >&2
    cat "$WORK/qemu-bad-gdt.log" >&2
    exit 1
fi

run_ext2_case() {
    local img="$1"
    local name="$2"
    local expected="$3"
    local log="$WORK/qemu-$name.log"

    set +e
    timeout 60 qemu-system-x86_64 -cdrom rbos.iso -serial stdio \
        -display none -no-reboot \
        -drive file="$img",if=none,id=rbdneg,format=raw \
        -device virtio-blk-pci,drive=rbdneg >"$log" 2>&1
    local rc=$?
    set -e
    if [ "$rc" -ne 0 ]; then
        echo "[FAIL] QEMU $name run exited with status $rc" >&2
        cat "$log" >&2
        exit 1
    fi
    if ! grep -qF -- "$expected" "$log"; then
        echo "[FAIL] $name did not produce $expected" >&2
        cat "$log" >&2
        exit 1
    fi
    if ! grep -qF -- 'RBOS_L5_BOOT_OK' "$log"; then
        echo "[FAIL] boot did not continue after $name" >&2
        cat "$log" >&2
        exit 1
    fi
    if grep -qF -- 'RBOS_L5_SELFTEST_FAIL' "$log"; then
        echo "[FAIL] $name aborted the Layer 5 self-test" >&2
        cat "$log" >&2
        exit 1
    fi
}

run_superblock_case() {
    local name="$1"
    local offset="$2"
    local value="$3"
    local img="$WORK/neg-$name.img"

    ext4_small "$img"
    python3 - "$img" "$offset" "$value" <<'PY'
import struct
import sys

with open(sys.argv[1], 'r+b') as image:
    image.seek(1024 + int(sys.argv[2], 0))
    image.write(struct.pack('<I', int(sys.argv[3], 0)))
PY
    run_ext2_case "$img" "$name" 'RBOS_L5_EXT2_ABSENT'
}

run_superblock_case unsupported_recover 96 0x0004
run_superblock_case unsupported_inline_data 96 0x8000
run_superblock_case unsupported_largedir 96 0x4000
run_superblock_case huge_inodes_per_group 40 0x10000
run_superblock_case huge_blocks_per_group 32 0x10000
run_superblock_case bad_first_data_block 20 0
run_superblock_case impossible_inodes_count 0 0xFFFFFF00

INODE_OVERFLOW_IMG="$WORK/neg-inode-table-overflow.img"
ext4_small "$INODE_OVERFLOW_IMG"
python3 - "$INODE_OVERFLOW_IMG" <<'PY'
import struct
import sys

with open(sys.argv[1], 'r+b') as image:
    image.seek(1024)
    superblock = image.read(1024)
    blocks_count = struct.unpack_from('<I', superblock, 4)[0]
    first_data_block = struct.unpack_from('<I', superblock, 20)[0]
    log_block_size = struct.unpack_from('<I', superblock, 24)[0]
    block_size = 1024 << log_block_size
    image.seek((first_data_block + 1) * block_size + 8)
    image.write(struct.pack('<I', blocks_count))
PY
run_ext2_case "$INODE_OVERFLOW_IMG" inode_table_overflow \
    'RBOS_L5_EXT2_MOUNT_UNSUPPORTED'

echo "[PASS] ext2-readonly: Ext2 superblock, feature allowlist, group descriptors, inode and dirent parsing, malformed-entry/cycle/name sanitization, direct/single/double/triple indirect reads, sparse holes, invalid-block holes, empty/unicode entries, unsupported special files, offset/EOF handling, VFS dcache lookup, heap-bounded large directories, retryable partial directory scans and read-only enforcement verified in headless QEMU"
