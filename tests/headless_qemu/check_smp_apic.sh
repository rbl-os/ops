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

hexdec() {
    printf '%d' "0x$1"
}

fail_log() {
    local log="$1"
    shift
    echo "[FAIL] $*" >&2
    cat "$log" >&2
    exit 1
}

run_qemu() {
    local cpus="$1"
    local log="$2"
    local rc

    set +e
    timeout 90 qemu-system-x86_64 -smp "$cpus" -cdrom rbos.iso \
        -serial stdio -display none -no-reboot >"$log" 2>&1
    rc=$?
    set -e

    if [ "$rc" -ne 0 ]; then
        fail_log "$log" "QEMU -smp $cpus exited with status $rc (expected clean ACPI poweroff)"
    fi
}

require_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"

    if ! grep -qF "$marker" "$log"; then
        fail_log "$log" "$description ($marker missing)"
    fi
}

require_regex() {
    local log="$1"
    local pattern="$2"
    local description="$3"

    if ! grep -Eq "$pattern" "$log"; then
        fail_log "$log" "$description (pattern $pattern missing)"
    fi
}

forbid_marker() {
    local log="$1"
    local marker="$2"
    local description="$3"

    if grep -qF "$marker" "$log"; then
        fail_log "$log" "$description ($marker present)"
    fi
}

check_spinlock() {
    local log="$1"
    local cpus="$2"
    local cpus_hex="$3"
    local line iter total expected want

    line="$(grep -E "RBOS_L1_SMP_SPINLOCK_OK CPUS=${cpus_hex} ITER=[0-9a-f]+ TOTAL=[0-9a-f]+ EXPECTED=[0-9a-f]+" "$log" | tail -n1 || true)"
    if [ -z "$line" ]; then
        fail_log "$log" "spinlock marker missing or malformed for -smp $cpus"
    fi

    iter="$(printf '%s\n' "$line" | sed -n 's/.* ITER=\([0-9a-f]*\).*/\1/p')"
    total="$(printf '%s\n' "$line" | sed -n 's/.* TOTAL=\([0-9a-f]*\).*/\1/p')"
    expected="$(printf '%s\n' "$line" | sed -n 's/.* EXPECTED=\([0-9a-f]*\).*/\1/p')"
    iter="$(hexdec "$iter")"
    total="$(hexdec "$total")"
    expected="$(hexdec "$expected")"
    want=$((cpus * 4096))

    if [ "$iter" -ne 4096 ] || [ "$expected" -ne "$want" ] || [ "$total" -ne "$want" ]; then
        fail_log "$log" "spinlock counters wrong for -smp $cpus (ITER=$iter TOTAL=$total EXPECTED=$expected want=$want)"
    fi
}

check_ap_online() {
    local log="$1"
    local cpus="$2"
    local expected=$((cpus - 1))
    local ids total unique

    ids="$(grep -oE 'RBOS_L1_SMP_AP_ONLINE CPU=[0-9a-f]+ APIC_ID=[0-9a-f]+' "$log" | sed -n 's/.*APIC_ID=//p' || true)"
    total="$(printf '%s\n' "$ids" | grep -c . || true)"
    unique="$(printf '%s\n' "$ids" | sort -u | grep -c . || true)"

    if [ "$total" -ne "$expected" ] || [ "$unique" -ne "$expected" ]; then
        fail_log "$log" "application processors online mismatch for -smp $cpus (total=$total unique=$unique expected=$expected)"
    fi
}

check_madt_selftest() {
    local log="$1"
    local case_name

    require_marker "$log" 'RBOS_L1_SMP_MADT_SELFTEST_OK' 'MADT hardening self-test did not run'
    for case_name in length_low length_high checksum entry_truncated entry_short no_cpu_entries cpu_overflow; do
        require_marker "$log" "RBOS_L1_SMP_MADT_SELFTEST_CASE ${case_name}" "MADT self-test case ${case_name} was not exercised"
    done
}

check_case() {
    local cpus="$1"
    local log="$WORK/smp-${cpus}.log"
    local cpus_hex sent_hex ticking_hex

    cpus_hex="$(printf '%x' "$cpus")"
    sent_hex="$(printf '%x' $((cpus - 1)))"
    ticking_hex="$(printf '%x' $((cpus - 1)))"

    run_qemu "$cpus" "$log"

    check_madt_selftest "$log"
    require_marker "$log" "RBOS_L1_SMP_MADT_OK CPUS=${cpus_hex}" 'ACPI MADT did not enumerate the expected number of local APICs'
    require_regex "$log" "RBOS_L1_SMP_MADT_OK CPUS=${cpus_hex} ENTRIES=[0-9a-f]+ IOAPIC=[1-9a-f][0-9a-f]* " 'MADT marker is missing the I/O APIC inventory'
    require_marker "$log" 'RBOS_L1_SMP_BSP_APIC_OK' 'bootstrap local APIC was not initialized'
    require_marker "$log" "RBOS_L1_SMP_APIC_OK CPUS=${cpus_hex} ONLINE=${cpus_hex}" 'not every CPU initialized its local APIC'
    require_marker "$log" "RBOS_L1_SMP_BOOT_OK CPUS=${cpus_hex} ONLINE=${cpus_hex}" 'SMP boot marker missing'
    require_marker "$log" 'RBOS_L1_BOOT_OK' 'Layer 1 boot marker missing'

    check_ap_online "$log" "$cpus"
    check_spinlock "$log" "$cpus" "$cpus_hex"
    require_marker "$log" "RBOS_L1_SMP_PCPU_LOCK_OK CPUS=${cpus_hex} LOCKS=${cpus_hex}" 'per-CPU spinlocks were not exercised on every core'
    require_marker "$log" "RBOS_L1_SMP_IPI_OK SENT=${sent_hex} RECEIVED=${sent_hex} EXPECTED=${sent_hex}" 'IPI delivery did not reach every application processor'
    require_marker "$log" "RBOS_L1_SMP_AP_TIMER_OK CPUS=${cpus_hex} TICKING=${ticking_hex}" 'local APIC timers did not tick on every application processor'

    forbid_marker "$log" 'RBOS_L1_SMP_FAIL' 'SMP bring-up reported a failure'
    forbid_marker "$log" 'RBOS_L1_SMP_ABSENT' 'SMP support reported the ACPI MADT as absent'
    forbid_marker "$log" 'RBOS_L1_SMP_SKIP' 'SMP bring-up was skipped'
}

check_overflow() {
    local cpus=17
    local log="$WORK/smp-${cpus}.log"

    run_qemu "$cpus" "$log"

    check_madt_selftest "$log"
    require_marker "$log" 'RBOS_L1_SMP_FAIL cpu_overflow' 'CPU overflow beyond SMP_MAX_CPUS was not rejected explicitly'
    require_marker "$log" 'RBOS_L1_SMP_SKIP' 'CPU overflow did not fail SMP init cleanly'
    forbid_marker "$log" 'RBOS_L1_SMP_AP_ONLINE' 'application processors were started despite CPU overflow'
    require_marker "$log" 'RBOS_L1_BOOT_OK' 'Layer 1 boot marker missing after CPU overflow'
}

check_case 1
check_case 2
check_case 4
check_overflow

echo "[PASS] smp-apic: MADT hardening self-test, 1/2/4-core APIC bring-up, per-CPU spinlock contention, IPI delivery, local APIC timers, CPU-overflow rejection and headless QEMU boot verified"
