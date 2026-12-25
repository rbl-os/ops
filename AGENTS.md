# AGENTS.md - rbl-os/ops

Orchestrator directives for `rbl-os/ops` targeting `rbl-os/rbos`.

1. **18-Worker Cap / 2 Reserved CI Slots**: Never configure `max-parallel` above 18 in `.github/workflows/`.
2. **Zero UTF-8 BOMs**: `phases.json` and all `.sh`/`.yml` files must remain BOM-free UTF-8 with LF line endings.
3. **Single-Target Delta Gates**: Verify only modified components with `ops-core/verify.sh`.
4. **Honest Status Reporting**: Never mark a phase `"completed"` unless `ops-core/verify.sh` returns exit code `0`.
