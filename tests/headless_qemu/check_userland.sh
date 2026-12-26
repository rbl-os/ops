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
python3 - "$LOG" <<'PY'
import os
import select
import subprocess
import sys
import time

log_path = sys.argv[1]
command = [
    "qemu-system-x86_64",
    "-cdrom", "rbos.iso",
    "-serial", "stdio",
    "-display", "none",
    "-no-reboot",
]
session = [
    "echo RBOS_L6_INTERACTIVE_ECHO_OK",
    "pwd",
    "mkdir -p /tmp/interactive",
    "echo interactive file > /tmp/interactive/note.txt",
    "cat /tmp/interactive/note.txt",
    "ls /tmp/interactive",
    "uname",
    "exit",
]

process = subprocess.Popen(
    command,
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    stderr=subprocess.STDOUT,
)
stream = process.stdout
descriptor = stream.fileno()
deadline = time.time() + 30.0
buffer = b""
sent = False
timed_out = False
log = open(log_path, "wb")

try:
    while True:
        if time.time() > deadline:
            timed_out = True
            process.kill()
            break

        ready, _, _ = select.select([descriptor], [], [], 0.2)
        if ready:
            chunk = os.read(descriptor, 4096)
            if chunk:
                log.write(chunk)
                log.flush()
                buffer += chunk
                if not sent and b"SHELL_READY" in buffer:
                    for line in session:
                        for byte in (line + "\n").encode():
                            try:
                                process.stdin.write(bytes([byte]))
                                process.stdin.flush()
                            except BrokenPipeError:
                                break
                            time.sleep(0.003)
                    sent = True
            elif process.poll() is not None:
                break
        elif process.poll() is not None:
            break

    try:
        status = process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill()
        status = process.wait()
finally:
    log.close()

if timed_out:
    status = 124
sys.exit(status)
PY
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

require_marker 'RBOS_L6_INIT_OK PID=1' 'PID 1 init was not registered'
require_marker 'RBOS_L6_VFS_OK' 'userland VFS runtime did not initialize'
require_marker 'RBOS_L6_RC_SOURCE=initrd' 'init did not load /etc/rc from the TarFS initrd'
require_marker 'RBOS_L6_SH_RC_BEGIN' 'init did not hand the boot script to sh'
require_marker 'RBOS_L6_COREUTILS_OK' 'sh coreutils script did not complete'
require_marker 'RBOS_L6_SH_RC_END' 'sh boot script did not finish'
require_marker 'RBOS_L6_SHELL_READY' 'interactive shell was not ready'
require_marker 'SHELL_READY' 'SHELL_READY marker missing'
require_marker 'Redblue Sovereign OS rbos 0.1.0 x86_64' 'uname coreutil did not run'
require_marker 'sovereign userland online' 'echo/cat redirection coreutils failed'
require_marker 'RBOS_L6_INTERACTIVE_ECHO_OK' 'interactive sh command did not execute'
require_marker 'interactive file' 'interactive cat/redirection did not execute'
require_marker 'RBOS_L6_SHELL_EXIT' 'interactive shell did not exit'
require_marker 'RBOS_L6_BOOT_OK' 'Layer 6 boot marker missing'

if grep -q 'RBOS_L6_COREUTILS_FAIL' "$LOG"; then
    echo "[FAIL] coreutils reported a failure" >&2
    cat "$LOG" >&2
    exit 1
fi

if [ "$QEMU_RC" -ne 0 ]; then
    echo "[FAIL] QEMU exited with status $QEMU_RC (expected clean ACPI poweroff)" >&2
    cat "$LOG" >&2
    exit 1
fi

echo "[PASS] userland-shell: PID 1 init, TarFS /etc/rc, sh boot script, coreutils over VFS and interactive COM1 shell verified in headless QEMU"
