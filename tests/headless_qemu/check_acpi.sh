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
timeout 30 qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot >"$LOG" 2>&1
QEMU_RC=$?
set -e

check_marker() {
    if ! grep -qF "$1" "$LOG"; then
        echo "[FAIL] $2" >&2
        cat "$LOG" >&2
        exit 1
    fi
}

check_marker 'RBOS_L4_ACPI_FADT_OK' 'ACPI FADT parser did not validate the table header'
check_marker 'RBOS_L4_ACPI_AML_OK' 'ACPI AML parser failed its _S5_ self-test'
check_marker 'RBOS_L4_ACPI_TABLE_OK' 'ACPI table self-test failed fallback/checksum hardening'
check_marker 'RBOS_L4_ACPI_S5_READY' 'ACPI S5 sleep state was not discovered'
check_marker 'RBOS_L4_ACPI_OK' 'ACPI FADT/S5 shutdown state was not discovered'
check_marker 'RBOS_L4_ACPI_POWEROFF' 'ACPI S5 controller did not attempt a soft poweroff'
check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing'

if grep -q 'RBOS_L4_ACPI_FAIL' "$LOG"; then
    echo "[FAIL] ACPI driver reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -qF 'RBOS_L4_ACPI_AML_OK FORMS=7 MALFORMED=8' "$LOG"; then
    echo "[FAIL] ACPI AML self-test did not cover every _S5_ NameString form" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -qF 'RBOS_L4_ACPI_TABLE_OK XSDT_FALLBACK=1 HIGH_REJECT=1 DSDT_CHECKSUM=1 XDSDT_FALLBACK=1 XPM1=1' "$LOG"; then
    echo "[FAIL] ACPI table self-test did not cover XSDT fallback, high-address rejection, DSDT checksum or XPM1 parsing" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ACPI_FADT_OK REV=[0-9a-f]+ LEN=[0-9a-f]+ PM1A=[1-9a-f][0-9a-f]* PM1B=[0-9a-f]+ SMI=[0-9a-f]+ DSDT=[1-9a-f][0-9a-f]*' "$LOG"; then
    echo "[FAIL] FADT marker missing revision, length, PM1 control block or nonzero DSDT address" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ACPI_S5_READY FOUND=1 SLP_TYPA=[0-9a-f]+ SLP_TYPB=[0-9a-f]+ SLP_EN=2000' "$LOG"; then
    echo "[FAIL] S5 sleep-type package was not parsed from the ACPI namespace" >&2
    cat "$LOG" >&2
    exit 1
fi

if ! grep -Eq 'RBOS_L4_ACPI_POWEROFF PM1A=[1-9a-f][0-9a-f]* PM1B=[0-9a-f]+ SLP_TYPA=[0-9a-f]+ SLP_TYPB=[0-9a-f]+ VALUE_A=[1-9a-f][0-9a-f]*' "$LOG"; then
    echo "[FAIL] poweroff marker missing the discovered PM1 control block or SLP_EN value" >&2
    cat "$LOG" >&2
    exit 1
fi

FADT_PM1A="$(sed -n 's/.*RBOS_L4_ACPI_FADT_OK .*PM1A=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"
OK_PM1A="$(sed -n 's/.*RBOS_L4_ACPI_OK .*PM1A=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"
POWEROFF_PM1A="$(sed -n 's/.*RBOS_L4_ACPI_POWEROFF PM1A=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"
SLP_TYPA="$(sed -n 's/.*RBOS_L4_ACPI_S5_READY .*SLP_TYPA=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"
SLP_TYPB="$(sed -n 's/.*RBOS_L4_ACPI_S5_READY .*SLP_TYPB=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"
VALUE_A="$(sed -n 's/.*RBOS_L4_ACPI_POWEROFF .*VALUE_A=\([0-9a-f]*\).*/\1/p' "$LOG" | tail -n 1)"

if [ -z "$FADT_PM1A" ] || [ "$FADT_PM1A" != "$OK_PM1A" ] || [ "$FADT_PM1A" != "$POWEROFF_PM1A" ]; then
    echo "[FAIL] ACPI PM1a control block was not consistent across parse and poweroff" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ -z "$SLP_TYPA" ] || [ -z "$SLP_TYPB" ] || [ -z "$VALUE_A" ]; then
    echo "[FAIL] ACPI poweroff marker did not expose parsed sleep types and PM1 value" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$SLP_TYPA" != "0" ] || [ "$SLP_TYPB" != "0" ]; then
    echo "[FAIL] QEMU _S5_ sleep types were not parsed as the expected 0/0" >&2
    cat "$LOG" >&2
    exit 1
fi

EXPECTED_A=$(( (16#$SLP_TYPA << 10) | 0x2000 ))
if [ $((16#$VALUE_A)) -ne "$EXPECTED_A" ]; then
    echo "[FAIL] ACPI poweroff VALUE_A does not match SLP_TYPA<<10 | SLP_EN" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI S5 poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] acpi-power: RSDP/RSDT/XSDT walk, FADT checksum, DSDT _S5_ package and PM1 S5 soft-poweroff verified in headless QEMU"
