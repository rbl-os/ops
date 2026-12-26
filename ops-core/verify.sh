#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

cmd="${1:-}"

case "$cmd" in
  fd-table-dup)
    rb test sim/tests/sim-fd-table-dup_test.rb
    ;;
  sim-ipc-pipes)
    rb test sim/tests/sim-ipc-pipes_test.rb
    ;;
  kpipe-ringbuf)
    rb test sim/tests/sim-kpipe-ringbuf_test.rb
    ;;
  ps2-keyboard-irq)
    rb test sim/tests/sim-ps2-keyboard-irq_test.rb
    ;;
  pit-hpet-clock)
    rb test sim/tests/sim-pit-hpet-clock_test.rb
    ;;
  demand-paging)
    make test-mmap-demand-headless
    ;;
  procfs-sysfs)
    make test-procfs-sysfs-headless
    ;;
  smp-apic)
    make test-smp-apic-headless
    ;;
  net-tcpip)
    make test-net-tcpip-headless
    ;;
  elf-loader)
    make test-elf-loader-headless
    ;;
  vm-guard-pages)
    make test-vm-guard-pages-headless
    ;;
  futex-wait-queues)
    make test-futex-wait-queues-headless
    ;;
  posix-signals)
    make test-posix-signals-headless
    ;;
  virtio-rng-entropy)
    make test-virtio-rng-entropy-headless
    ;;
  ext2-readonly)
    make test-ext2-readonly-headless
    ;;
  tmpfs-vfs)
    rb test sim/tests/sim-vfs_test.rb
    rb test sim/tests/sim-tmpfs-vfs_test.rb
    make test-vfs-headless
    ;;
  sim-*)
    name="${cmd#sim-}"
    test_file="sim/tests/sim-${name}_test.rb"
    if [[ ! -f "$test_file" ]]; then
      echo "unknown sim target: $cmd" >&2
      exit 1
    fi
    rb test "$test_file"
    ;;
  "")
    echo "usage: $0 <target>" >&2
    exit 2
    ;;
  *)
    echo "unknown target: $cmd" >&2
    exit 1
    ;;
esac
