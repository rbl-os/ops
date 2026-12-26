# Out-of-Scope Findings & Upstream Core Blockers Ledger

Entries logged here follow `AGENTS.md` Section "Out-of-Scope Findings & Defect Protocol"
and `docs/FUTURE_ROADMAP_AND_DEFERRED.md` Section 31.1 (`[BLOCKED_BY_CORE]` / `[COMPILER_REGRESSION]`).

| ID | Status | Target Component | Summary | Reproduction Snippet | Upstream Link |
|---|---|---|---|---|---|
| RBOS-020-SMP-FAULT | `[BLOCKED_BY_CORE]` | `kernel/mem/mmap.c` | Cross-CPU concurrent page-fault coverage needs a per-process VM/CR3 model plus AP fault scheduling that is not available during Layer-2 boot; mmap serializes fault handling with a spinlock and rejects cross-space faults via `mmap_set_current_space`, but an actual two-AP fault race cannot be exercised yet. | `make test-mmap-demand-headless` covers serialized cross-space rejection (`RBOS_L2_MMAP_BINDING_OK`); no AP-side fault injection path exists. | - |
| RBOS-022-NET-USERLAND | `[DEFERRED]` | `kernel/net/net.c` | The TCP/IP stack is validated only by the kernel selftest (`net_selftest`): virtio-net ARP/IPv4 transmit plus loopback-only ICMP/UDP/TCP, including negative-path hardening. It is not integrated with userland sockets or file descriptors, there is no post-boot `net_poll`/blocking wait, and the selftest is the only consumer of the socket API. The positive run and the edge-case run are reported separately so the test cannot claim full userland networking. | `make test-net-tcpip-headless` emits `RBOS_L5_NET_POSITIVE_OK IPERR=0 IPFRAG=0 IPFOREIGN=0 UDPDROP=0 TCPERR=0`, then `RBOS_L5_NET_EDGE_OK`, then `RBOS_L5_NET_SELFTEST_ONLY`; `tests/headless_qemu/check_net_tcpip.sh` requires all three markers and the exact zero-error positive line. | - |
