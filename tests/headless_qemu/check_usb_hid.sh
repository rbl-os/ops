#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "[FAIL] qemu-system-x86_64 not found on PATH" >&2
    exit 1
}

make iso

TMPDIR="$(mktemp -d)"
QPID=""

cleanup() {
    if [ -n "$QPID" ] && kill -0 "$QPID" 2>/dev/null; then
        kill "$QPID" 2>/dev/null || true
        wait "$QPID" 2>/dev/null || true
    fi
    rm -rf "$TMPDIR"
}
trap cleanup EXIT

fail_log() {
    local message="$1"
    local log="$2"

    echo "[FAIL] $message" >&2
    cat "$log" >&2
    exit 1
}

check_marker() {
    local marker="$1"
    local message="$2"
    local log="$3"

    if ! grep -qF "$marker" "$log"; then
        fail_log "$message" "$log"
    fi
}

run_with_devices() {
    local log="$TMPDIR/serial-live.log"
    local qerr="$TMPDIR/qemu-live.err"
    local qmp="$TMPDIR/qmp.sock"

    qemu-system-x86_64 -cdrom rbos.iso -serial "file:$log" -display none -no-reboot \
        -device qemu-xhci,id=xhci0 \
        -device usb-mouse \
        -device usb-tablet \
        -qmp "unix:$qmp,server=on,wait=on" >"$qerr" 2>&1 </dev/null &
    QPID=$!

    python3 - "$qmp" "$log" <<'PY'
import json
import socket
import sys
import time

path = sys.argv[1]
log_path = sys.argv[2]
sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
sock.settimeout(15.0)
for _ in range(50):
    try:
        sock.connect(path)
        break
    except OSError:
        time.sleep(0.05)
else:
    raise SystemExit("unable to connect to QMP socket")

buffer = b""


def read_message():
    global buffer
    while b"\n" not in buffer:
        chunk = sock.recv(4096)
        if not chunk:
            raise SystemExit("QMP connection closed")
        buffer += chunk
    line, buffer = buffer.split(b"\n", 1)
    return json.loads(line.decode("utf-8"))


def read_reply():
    while True:
        message = read_message()
        if "return" in message or "error" in message:
            return message


def send(name, events, required=True):
    sock.sendall((json.dumps({"execute": "input-send-event",
                              "arguments": {"events": events}}) +
                  "\r\n").encode())
    reply = read_reply()
    if "error" in reply:
        if required:
            raise SystemExit("{} HID event injection failed: {}".format(
                name, reply))
        return False
    return True


read_message()
sock.sendall((json.dumps({"execute": "qmp_capabilities"}) + "\r\n").encode())
reply = read_reply()
if "error" in reply:
    raise SystemExit(reply)

for _ in range(1200):
    with open(log_path, "r", errors="replace") as serial:
        if "RBOS_L4_USB_HID_DRIVER_OK" in serial.read():
            break
    time.sleep(0.05)
else:
    raise SystemExit("USB xHCI HID driver did not initialize")

send("relative", [
    {"type": "rel", "data": {"axis": "x", "value": 37}},
    {"type": "rel", "data": {"axis": "y", "value": -23}},
])
time.sleep(0.05)
for button in ("left", "right", "middle", "side", "extra"):
    send("button-{}-down".format(button), [
        {"type": "btn", "data": {"down": True, "button": button}},
    ])
    time.sleep(0.04)
    send("button-{}-up".format(button), [
        {"type": "btn", "data": {"down": False, "button": button}},
    ])
    time.sleep(0.04)
time.sleep(0.05)
send("absolute", [
    {"type": "abs", "data": {"axis": "x", "value": 0}},
    {"type": "abs", "data": {"axis": "y", "value": 0}},
    {"type": "abs", "data": {"axis": "x", "value": 12345}},
    {"type": "abs", "data": {"axis": "y", "value": 23456}},
    {"type": "abs", "data": {"axis": "x", "value": 32767}},
    {"type": "abs", "data": {"axis": "y", "value": 32767}},
])
send("absolute-out-of-range", [
    {"type": "abs", "data": {"axis": "x", "value": 40000}},
    {"type": "abs", "data": {"axis": "y", "value": 40000}},
], required=False)
time.sleep(0.05)
for button in ("wheel-up", "wheel-down"):
    send("button-{}-down".format(button), [
        {"type": "btn", "data": {"down": True, "button": button}},
    ])
    time.sleep(0.25)
    send("button-{}-up".format(button), [
        {"type": "btn", "data": {"down": False, "button": button}},
    ])
    time.sleep(0.05)
time.sleep(0.05)
sock.close()
PY

    for _ in $(seq 1 1200); do
        if grep -q 'RBOS_L4_USB_HID_LIVE_OK' "$log" 2>/dev/null; then
            break
        fi
        if ! kill -0 "$QPID" 2>/dev/null; then
            break
        fi
        sleep 0.05
    done

    set +e
    for _ in $(seq 1 900); do
        if ! kill -0 "$QPID" 2>/dev/null; then
            break
        fi
        sleep 0.05
    done
    if kill -0 "$QPID" 2>/dev/null; then
        fail_log "QEMU did not power off after the USB HID live test" "$log"
    fi
    wait "$QPID"
    local qemu_rc=$?
    set -e
    QPID=""

    if [ "$qemu_rc" -ne 0 ]; then
        fail_log "QEMU live test exited with status $qemu_rc (expected clean ACPI poweroff)" "$log"
    fi

    check_marker 'RBOS_L4_USB_HID_DRIVER_OK' 'USB xHCI HID driver did not initialize' "$log"
    check_marker 'RBOS_L4_USB_HID_FIELDS_OK' 'USB HID report descriptor field self-test failed' "$log"
    check_marker 'RBOS_L4_USB_HID_DECODE_OK' 'USB HID report descriptor decoder self-test failed' "$log"
    check_marker 'RBOS_L4_USB_HID_LIVE_OK' 'no live USB HID event coverage reached the driver' "$log"
    check_marker 'RBOS_L4_USB_HID_REPORT' 'USB HID interrupt transfer did not deliver a report' "$log"
    check_marker 'RBOS_L4_USB_HID_EVENT' 'USB HID report did not decode into an input event' "$log"
    check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing' "$log"

    if grep -Eq 'RBOS_L4_USB_HID_(FAIL|FIELDS_FAIL|DECODE_FAIL|LIVE_ABSENT)' "$log"; then
        fail_log "USB HID driver reported a failure" "$log"
    fi

    if ! grep -Eq 'RBOS_L4_USB_HID_OK .*DEVICES=2 .*MICE=1 .*TABLETS=1' "$log"; then
        fail_log "USB HID driver did not enumerate both the mouse and tablet" "$log"
    fi

    local live_devices
    live_devices="$(grep -c 'RBOS_L4_USB_HID_LIVE_DEV' "$log" || true)"
    if [ "$live_devices" -ne 2 ]; then
        fail_log "USB HID live coverage was not reported for every ready device" "$log"
    fi

    if grep -q 'RBOS_L4_USB_HID_LIVE_DEV .*EVENTS=0' "$log"; then
        fail_log "a ready USB HID device never produced a live event" "$log"
    fi

    if ! grep -Eq 'RBOS_L4_USB_HID_LIVE_DEV .* REL=[1-9a-f][0-9a-f]*' "$log"; then
        fail_log "live relative mouse motion was not delivered" "$log"
    fi
    if ! grep -Eq 'RBOS_L4_USB_HID_LIVE_DEV .* ABS=[1-9a-f][0-9a-f]*' "$log"; then
        fail_log "live absolute tablet motion was not delivered" "$log"
    fi
    if ! grep -Eq 'RBOS_L4_USB_HID_LIVE_DEV .* KEY=[1-9a-f][0-9a-f]*' "$log"; then
        fail_log "live mouse/tablet button events were not delivered" "$log"
    fi
    if ! grep -Eq 'RBOS_L4_USB_HID_LIVE_DEV .* WHEEL=[1-9a-f][0-9a-f]*' "$log"; then
        fail_log "live vertical wheel events were not delivered" "$log"
    fi
}

run_without_devices() {
    local log="$TMPDIR/serial-absent.log"
    local qerr="$TMPDIR/qemu-absent.err"
    local qemu_rc

    set +e
    timeout 40 qemu-system-x86_64 -cdrom rbos.iso -serial "file:$log" \
        -display none -no-reboot -device qemu-xhci,id=xhci0 >"$qerr" 2>&1
    qemu_rc=$?
    set -e

    check_marker 'RBOS_L4_USB_HID_ABSENT' 'USB HID did not report ABSENT without attached HID devices' "$log"
    check_marker 'RBOS_L4_BOOT_OK' 'Layer 4 boot marker missing without attached HID devices' "$log"

    if grep -Eq 'RBOS_L4_USB_HID_(FAIL|FIELDS_FAIL|DECODE_FAIL|LIVE_ABSENT)' "$log"; then
        fail_log "USB HID driver reported a failure on the no-device path" "$log"
    fi

    if [ "$qemu_rc" -ne 0 ]; then
        fail_log "QEMU no-device test exited with status $qemu_rc (expected clean ACPI poweroff)" "$log"
    fi
}

run_with_devices
run_without_devices

echo "[PASS] usb-hid-mouse: xHCI enumeration, HID report decoding, per-device live mouse/tablet/wheel/button events and no-device ABSENT path verified in headless QEMU"
