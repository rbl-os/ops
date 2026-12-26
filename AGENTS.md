# AGENTS.md - authorss81/rbos

1. **Bottom-Up Layer Discipline**: Tier 1 runs pure Redblue under `sim/{src,tests}/` via `rb test`; Tier 2 implements layers 1..6 under `kernel/`, `fs/`, `userland/`, `desktop/` and validates in headless QEMU (`qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot`).
2. Never add placeholder mocks or bypass failed serial assertions.
3. If a Tier 2 capability requires unimplemented compiler primitives (Perceus/native codegen), log `[BLOCKED_BY_CORE]` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
