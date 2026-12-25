#!/usr/bin/env bash
# =============================================================================
# ops-core/dispatch.sh — Autonomous Dispatcher & Multi-Round Review/Fix Loop
# Track: rbos
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPS_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TRACK="rbos"
TARGET_REPO="${TARGET_REPO:-$OPS_ROOT/target-repo}"
RB_PKG_DIR="${RB_PKG_DIR:-$OPS_ROOT/rb-pkg}"
LOG_DIR="$OPS_ROOT/logs"
mkdir -p "$LOG_DIR" "$OPS_ROOT/phases"

MODE="${1:-tick}"
WORKER_ID="${WORKER_ID:-worker-1}"
WORKER_INDEX="${WORKER_INDEX:-0}"

IMPL_MODELS="${OPENCODE_IMPL_MODELS:-opencode/deepseek-v4.1-flash-free,opencode/big-pickle,opencode/glm-5.3-flash-free,opencode/beam-free}"
REVIEW_MODELS="${OPENCODE_REVIEW_MODELS:-opencode/deepseek-v4.1-flash-free,opencode/big-pickle,opencode/beam-free}"

log() {
    printf '[%s][%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$WORKER_ID" "$*" >&2
}

toolchain_ok() {
    command -v opencode >/dev/null 2>&1 || { log "opencode CLI not on PATH"; return 3; }
    return 0
}

infra_failure() {
    local logfile="$1"
    local pre="${2:-0}"
    tail -c "+$((pre + 1))" "$logfile" 2>/dev/null | grep -qiE         '(ECONNRESET|ETIMEDOUT|EAI_AGAIN|ENOTFOUND|429 Too Many Requests|rate limit|quota exceeded|service unavailable|bad gateway|502|503|504|HTTP[/ ]5[0-9]{2}|Model not found|ProviderModelNotFoundError|unknown model|invalid model|no such model|free usage limit|FreeTierError|insufficient quota|overloaded|unexpected server error|Upstream request failed|UnknownError|stream stalled)'
}

tree_fingerprint() {
    [ -d "$TARGET_REPO/.git" ] || { printf 'none'; return 0; }
    {
        git -C "$TARGET_REPO" rev-parse HEAD 2>/dev/null || true
        git -C "$TARGET_REPO" status --porcelain 2>/dev/null || true
        git -C "$TARGET_REPO" diff HEAD 2>/dev/null || true
        git -C "$TARGET_REPO" ls-files --others --exclude-standard -z 2>/dev/null | xargs -0 sha256sum 2>/dev/null || true
    } | sha256sum | cut -d' ' -f1
}

# Cumulative CPU ticks for a process and all of its descendants.
# A model that is thinking/streaming keeps consuming CPU even when its stdout
# is block-buffered and no bytes reach the log yet, so CPU activity is a far
# better liveness signal than "did the log file grow".
proc_tree_cpu_ticks() {
    python3 - "$1" <<'PY' 2>/dev/null || echo 0
import os, sys
root = int(sys.argv[1])
parents, cpu = {}, {}
for d in os.listdir('/proc'):
    if not d.isdigit():
        continue
    try:
        with open(f'/proc/{d}/stat', 'r') as fh:
            raw = fh.read()
        close = raw.rfind(')')
        fields = raw[close + 2:].split()
        pid = int(d)
        parents[pid] = int(fields[1])
        cpu[pid] = int(fields[11]) + int(fields[12])
    except Exception:
        continue
members, stack = {root}, [root]
while stack:
    cur = stack.pop()
    for pid, ppid in parents.items():
        if ppid == cur and pid not in members:
            members.add(pid)
            stack.append(pid)
print(sum(cpu.get(p, 0) for p in members))
PY
}

assert_reviewer_read_only() {
    # Any known-good config satisfies the contract, and the worker installs a
    # known-good one at $HOME/.config/opencode/opencode.json. The old version
    # looked at the target repository's file FIRST and stopped there, so a
    # target whose committed opencode.json predates the reviewer block made
    # every review REFUSE ("reviewer config missing strict read-only deny
    # permissions") even though a valid config was sitting right beside it.
    # That is what kept every package and app phase landing work but never
    # shipping it. Test each candidate; one strict config is enough.
    local cfg
    for cfg in "$TARGET_REPO/opencode.json" "$HOME/.config/opencode/opencode.json"; do
        [ -f "$cfg" ] || continue
        if python3 - "$cfg" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1], "r", encoding="utf-8"))
except Exception:
    sys.exit(1)
rev = (d.get("agent") or {}).get("reviewer") or {}
if rev.get("mode") != "primary":
    sys.exit(1)
perm = rev.get("permission") or {}
for k in ("edit", "write", "bash", "task", "webfetch", "websearch", "external_directory", "todowrite", "skill", "lsp", "question", "doom_loop"):
    if perm.get(k) != "deny":
        sys.exit(1)
PY
        then
            return 0
        fi
    done
    return 1
}

rotate_key() {
    local pool="${RBOPS_KEY_POOL:-}"
    [ -n "$pool" ] || return 1
    local pick
    # RBOPS_KEY_POOL is comma-joined, so it must be split into lines before the
    # pick. The old `printf '%s\n' $pool` word-split on whitespace only and
    # handed the whole "k1,k2,k3," string to the CLI as one invalid key.
    pick=$(printf '%s' "$pool" | tr ',' '\n' | sed '/^[[:space:]]*$/d'         | grep -vxF "${OPENCODE_API_KEY:-}" | shuf -n 1 2>/dev/null || true)
    [ -n "$pick" ] || return 1
    export OPENCODE_API_KEY="$pick"
    log "rotated OPENCODE_API_KEY after quota/rate failure"
    return 0
}

run_agent() {
    local models="$1"
    local logfile="$2"
    local msg="$3"
    shift 3

    local role="${RBOPS_AGENT_ROLE:-build}"
    local call_timeout="${MODEL_TIMEOUT:-3600}"
    local idle_cap="${RBOPS_IDLE_TIMEOUT:-3600}"
    local min_output="${RBOPS_MIN_OUTPUT:-500}"
    local extra_args=()
    local run_dir="."
    local fwd_args=()
    while [ "$#" -gt 0 ]; do
        if [ "$1" = "--dir" ] && [ "$#" -ge 2 ]; then
            run_dir="$2"
            shift 2
        else
            fwd_args+=("$1")
            shift
        fi
    done

    if [ "$role" = "review" ]; then
        local review_cap="${RBOPS_REVIEW_TIMEOUT:-1800}"
        idle_cap="${RBOPS_REVIEW_IDLE_TIMEOUT:-1800}"
        [ "$call_timeout" -gt "$review_cap" ] && call_timeout="$review_cap"
        if assert_reviewer_read_only; then
            extra_args+=(--agent reviewer)
        else
            log "REVIEW REFUSED: reviewer config missing strict read-only deny permissions"
            return 1
        fi
    fi

    local call_msg="$msg"
    local pfile=""
    local msg_bytes
    msg_bytes=$(printf '%s' "$call_msg" | wc -c)
    if [ "$msg_bytes" -gt 95000 ]; then
        pfile="$TARGET_REPO/.rbops_prompt.${WORKER_ID}.$$.txt"
        printf '%s' "$call_msg" > "$pfile"
        call_msg="Read and execute the full task instructions stored in ${pfile}."
    fi

    local nowork_count=0 nowork_note=""
    local m code pre post growth cur_bytes last_bytes last_act_ts now_ts idle_for eff_idle stalled tree_before tree_after cur_tree cur_cpu last_cpu ag_pid
    # A mutable model queue: on a rate/quota error we rotate to a spare key
    # and retry the SAME model, because capacity lives in the key, not in
    # another model name. The old loop only moved to the next model, so a
    # spent key took the whole phase down with it.
    local model_queue rotations turn_start turn_budget quota_seen
    if [ "${RBOPS_JITTER_DONE:-0}" -eq 0 ]; then
        RBOPS_JITTER_DONE=1
        sleep $(( (RANDOM % 25) + 5 ))
    fi
    model_queue="$(echo "$models" | tr ',' ' ')"
    rotations=0
    quota_seen=0
    turn_budget="${RBOPS_TURN_BUDGET:-5400}"
    turn_start=$(date +%s)
    while [ -n "$(echo "$model_queue" | tr -d ' ')" ]; do
        model_queue="$(echo $model_queue)"
        m="${model_queue%% *}"
        model_queue="${model_queue#"$m"}"
        [ -n "$m" ] || continue
        if [ "$role" = "build" ]; then
            nw_hits=$(grep -cxF "$m" "$LOG_DIR/zero_work_models" 2>/dev/null || true)
            [ -n "$nw_hits" ] || nw_hits=0
            if [ "$nw_hits" -ge 2 ]; then
                log "skipping model $m: $nw_hits zero-edit turns earlier in this job"
                continue
            fi
        fi
        turn_used=$(( $(date +%s) - turn_start ))
        if [ "$turn_used" -ge "$turn_budget" ]; then
            log "turn budget ${turn_budget}s spent on this phase; stopping the model chain instead of burning another hour."
            break
        fi
        local _remaining=$(( turn_budget - turn_used ))
        if [ "$_remaining" -lt "$call_timeout" ]; then
            [ "$_remaining" -lt 60 ] && _remaining=60
            call_timeout="$_remaining"
        fi
        log "invoking model -> $m (role: $role)"

        local eff_msg="$call_msg"
        if [ -n "$eff_msg" ] && [ -n "$nowork_note" ]; then
            eff_msg="${nowork_note}
${eff_msg}"
        fi

        pre=$(wc -c < "$logfile" 2>/dev/null || echo 0)
        tree_start="$(tree_fingerprint)"
        tree_before="$tree_start"
        last_bytes="$pre"
        last_act_ts=$(date +%s)
        last_cpu=""
        stalled=0
        quota_aborted=0
        QUOTA_HIT=0
        code=0

        if [ -n "$eff_msg" ]; then
            (cd "$run_dir" && exec timeout "$call_timeout" opencode run --print-logs --log-level warn --model "$m" "${extra_args[@]}" "${fwd_args[@]}" "$eff_msg") >>"$logfile" 2>&1 &
        else
            (cd "$run_dir" && exec timeout "$call_timeout" opencode run --print-logs --log-level warn --model "$m" "${extra_args[@]}" "${fwd_args[@]}") >>"$logfile" 2>&1 &
        fi
        ag_pid=$!

        local _q=0
        while [ "$_q" -lt 5 ] && kill -0 "$ag_pid" 2>/dev/null; do
            sleep 0.5
            _q=$((_q + 1))
        done

        while kill -0 "$ag_pid" 2>/dev/null; do
            sleep 15
            kill -0 "$ag_pid" 2>/dev/null || break
            # A free-tier key that reports "Free usage limit reached" keeps the
            # CLI retrying internally for the whole idle cap (~30 min), so the
            # key rotation below never got a chance in time. Detect the limit
            # inside the first tick and abort the call so the next attempt runs
            # on a fresh key.
            if tail -c "+$((pre + 1))" "$logfile" 2>/dev/null | grep -qiE                 '(Free usage limit reached|free usage limit|balance is empty|insufficient quota|quota exceeded|429 Too Many Requests|rate limit exceeded)'; then
                quota_aborted=1
                log "model $m hit quota/rate limit; aborting turn immediately to respawn on a fresh VM"
                kill -TERM "$ag_pid" 2>/dev/null || true
                sleep 2
                kill -KILL "$ag_pid" 2>/dev/null || true
                break
            fi
            [ "$idle_cap" -gt 0 ] || continue
            now_ts=$(date +%s)
            cur_bytes=$(wc -c < "$logfile" 2>/dev/null || echo 0)
            cur_tree="$(tree_fingerprint)"
            cur_cpu="$(proc_tree_cpu_ticks "$ag_pid")"
            if [ "$cur_bytes" -gt "$last_bytes" ] || [ "$cur_tree" != "$tree_before" ] || { [ -n "$cur_cpu" ] && [ "$cur_cpu" != "$last_cpu" ]; }; then
                last_bytes="$cur_bytes"
                tree_before="$cur_tree"
                last_cpu="$cur_cpu"
                last_act_ts="$now_ts"
            else
                idle_for=$((now_ts - last_act_ts))
                eff_idle="$idle_cap"
                if [ "$idle_for" -ge "$eff_idle" ]; then
                    stalled=1
                    log "model $m stalled (no log/tree/CPU activity for ${idle_for}s >= ${eff_idle}s) — terminating early"
                    kill -TERM "$ag_pid" 2>/dev/null || true
                    sleep 2
                    kill -KILL "$ag_pid" 2>/dev/null || true
                    break
                fi
            fi
        done
        wait "$ag_pid" 2>/dev/null || code=$?
        [ "$stalled" -eq 1 ] && [ "$code" -eq 0 ] && code=124

        post=$(wc -c < "$logfile" 2>/dev/null || echo 0)
        growth=$((post - pre))
        tree_after="$(tree_fingerprint)"

        if [ "$role" = "build" ] && [ "$stalled" -eq 0 ] && [ "$code" -eq 0 ] && [ "$tree_after" = "$tree_start" ] && [ "${RBOPS_ALLOW_CLEAN_RESUME:-0}" != "1" ]; then
            nowork_count=$((nowork_count + 1))
            log "model $m exited 0 (+$growth bytes) but made zero workspace edits (no_work=$nowork_count)"
            mkdir -p "$LOG_DIR" 2>/dev/null || true
            printf '%s
' "$m" >> "$LOG_DIR/zero_work_models" 2>/dev/null || true
            nowork_note="NOTE: Prior model '$m' exited without editing any files. You MUST inspect the workspace and write/edit the required source and test files."
            if [ "$nowork_count" -ge 2 ]; then
                [ -z "$pfile" ] || rm -f "$pfile"
                log "ERROR: 2 consecutive build models made zero workspace edits."
                return 76
            fi
            continue
        fi

        if [ "$quota_aborted" -eq 1 ] || tail -c "+$((pre + 1))" "$logfile" 2>/dev/null | grep -qiE             '(Free usage limit reached|free usage limit|balance is empty|insufficient quota|quota exceeded|429 Too Many Requests|rate limit exceeded)'; then
            QUOTA_HIT=1
            [ -z "$pfile" ] || rm -f "$pfile"
            log "quota/rate limit hit on $m; terminating turn immediately to checkpoint WIP and respawn on a fresh VM (skipping model fallback)."
            return 1
        fi

        if [ "$stalled" -eq 0 ] && [ "$code" -eq 0 ] && { [ "$growth" -ge "$min_output" ] || [ "${RBOPS_ALLOW_CLEAN_RESUME:-0}" = "1" ]; }; then
            [ -z "$pfile" ] || rm -f "$pfile"
            log "model $m completed turn cleanly (+$growth bytes)."
            return 0
        else
            log "model $m exited $code (growth: $growth bytes). Trying next fallback..."
        fi
    done

    [ -z "$pfile" ] || rm -f "$pfile"
    if [ "$quota_seen" -eq 1 ]; then
        QUOTA_HIT=1
        log "quota/rate limit hit across all models in chain; checkpointing WIP to respawn on a fresh VM."
    else
        log "ERROR: all models in chain exhausted."
    fi
    return 1
}

select_phase() {
    if [ -f "$OPS_ROOT/phases/.stop" ]; then
        log "phases/.stop present — pipeline halted"
        return 3
    fi
    local phases_file="$OPS_ROOT/phases.json"
    if [ ! -f "$phases_file" ]; then
        log "phases.json missing"
        return 1
    fi

    python3 - "$phases_file" "$WORKER_INDEX" <<'PY'
import json, sys

phases_path = sys.argv[1]
worker_idx = int(sys.argv[2]) if len(sys.argv) > 2 else 0

with open(phases_path, "r", encoding="utf-8") as fh:
    data = json.load(fh)

if data.get("locked", False):
    print("LOCKED:" + str(data.get("lock_reason", "Staging lock active")))
    sys.exit(2)

phases = data.get("phases", [])
completed_ids = {p["id"] for p in phases if p.get("status") == "completed"}

eligible_fresh = []
eligible_yielded = []
for p in phases:
    if p.get("status") != "pending":
        continue
    deps = p.get("depends_on") or []
    if all(d in completed_ids for d in deps):
        if int(p.get("deferred_attempts") or 0) >= 3:
            eligible_yielded.append(p["id"])
        else:
            eligible_fresh.append(p["id"])

eligible = eligible_fresh + eligible_yielded
if not eligible:
    sys.exit(3)

chosen = eligible[worker_idx] if worker_idx < len(eligible) else eligible[0]
print(chosen)
PY
}

CHECKPOINT_SECS="${RBOPS_CHECKPOINT_SECS:-30}"
WIP_PID=""
WIP_PHASE=""
LAST_WIP_TREE=""

push_wip_checkpoint() {
    local phase_id="$1"
    [ -d "$TARGET_REPO/.git" ] || return 0
    local dirty tmp_idx tree commit
    dirty="$(git -C "$TARGET_REPO" status --porcelain 2>/dev/null || true)"
    [ -n "$dirty" ] || return 0
    tmp_idx="$(mktemp)"
    rm -f "$tmp_idx"
    if ! GIT_INDEX_FILE="$tmp_idx" git -C "$TARGET_REPO" read-tree HEAD >/dev/null 2>&1; then
        rm -f "$tmp_idx"
        return 0
    fi
    GIT_INDEX_FILE="$tmp_idx" git -C "$TARGET_REPO" add -A >/dev/null 2>&1 || { rm -f "$tmp_idx"; return 0; }
    (cd "$TARGET_REPO" && find . \( -path '*/tests/fixtures/*' -o -path '*/tests/fixtures-*/*' \) \( -type f -o -type l \) ! -name '*.rbc' -exec env GIT_INDEX_FILE="$tmp_idx" git add -f -- {} + 2>/dev/null || true)
    tree="$(GIT_INDEX_FILE="$tmp_idx" git -C "$TARGET_REPO" write-tree 2>/dev/null || true)"
    rm -f "$tmp_idx"
    [ -n "$tree" ] || return 0
    [ "$tree" != "${LAST_WIP_TREE:-}" ] || return 0
    # The checkpoint is a SNAPSHOT with no parent, and that shape is forced by
    # two facts of the job: the target clone is a depth-50 checkout of a
    # DIFFERENT repository (no credential for the ops repo), and the ops clone
    # is a shallow checkout, which git refuses to update with a commit from a
    # foreign root ("shallow roots are not allowed to be updated"). A parented
    # commit was therefore rejected on every tick, silently, which is why the
    # wip/* branches never appeared even though the same code passed locally
    # against non-shallow clones. A root commit is self-contained: the shallow
    # ops clone accepts it, and the ops clone's own origin credential pushes it.
    local cp_ref err base
    base="$(git -C "$TARGET_REPO" rev-parse HEAD 2>/dev/null || echo unknown)"
    commit="$(git -C "$TARGET_REPO" commit-tree "$tree" -m "wip: $phase_id base=$base $(date -u +%s)" 2>/dev/null || true)"
    [ -n "$commit" ] || return 0
    git -C "$TARGET_REPO" update-ref "refs/redblue-wip/$phase_id" "$commit" 2>/dev/null || true
    cp_ref="refs/redblue-wip-cp/$phase_id"
    if ! err="$(git -C "$OPS_ROOT" fetch -f "$TARGET_REPO" "+refs/redblue-wip/$phase_id:$cp_ref" 2>&1)"; then
        log "WIP checkpoint transfer failed for wip/$phase_id: $(printf '%s' "$err" | tail -n 2 | tr '\012' ' ' | cut -c1-400)"
        git -C "$TARGET_REPO" diff HEAD > "${LOG_DIR:-/tmp}/wip-${phase_id}.patch" 2>/dev/null || true
        return 0
    fi
    # A fetch can exit 0 while writing nothing (that is what the shallow-root
    # rejection looked like), so never trust the exit code alone.
    if [ -z "$(git -C "$OPS_ROOT" rev-parse --verify --quiet "$cp_ref" 2>/dev/null || true)" ]; then
        log "WIP checkpoint transfer produced no ref for wip/$phase_id; keeping a patch instead"
        git -C "$TARGET_REPO" diff HEAD > "${LOG_DIR:-/tmp}/wip-${phase_id}.patch" 2>/dev/null || true
        return 0
    fi
    if err="$(git -C "$OPS_ROOT" push -f origin "$cp_ref:refs/heads/wip/$phase_id" 2>&1)"; then
        local remote_sha
        remote_sha="$(git -C "$OPS_ROOT" ls-remote --heads origin "refs/heads/wip/$phase_id" 2>/dev/null | awk '{print $1}' | head -n 1 || true)"
        if [ "$remote_sha" = "$commit" ]; then
            LAST_WIP_TREE="$tree"
            log "WIP checkpoint saved & verified on origin/wip/$phase_id ($commit)"
        else
            log "WIP checkpoint verification failed for wip/$phase_id (remote='$remote_sha' expected='$commit'); saving patch fallback"
            git -C "$TARGET_REPO" add -N . >/dev/null 2>&1 || true
            git -C "$TARGET_REPO" diff HEAD > "${LOG_DIR:-/tmp}/wip-${phase_id}.patch" 2>/dev/null || true
        fi
    else
        log "WIP checkpoint push failed for wip/$phase_id: $(printf '%s' "$err" | tail -n 2 | tr '\012' ' ' | cut -c1-400)"
        # Never lose the work even when the branch push is refused: keep a patch
        # inside logs/ so the run artifact always carries the interrupted state.
        git -C "$TARGET_REPO" add -N . >/dev/null 2>&1 || true
        git -C "$TARGET_REPO" diff HEAD > "${LOG_DIR:-/tmp}/wip-${phase_id}.patch" 2>/dev/null || true
    fi
}

start_checkpoint_loop() {
    local phase_id="$1"
    WIP_PHASE="$phase_id"
    (
        while sleep "$CHECKPOINT_SECS"; do
            push_wip_checkpoint "$phase_id" || true
        done
    ) >>"${LOG_DIR:-/tmp}/wip_checkpoint.log" 2>&1 &
    WIP_PID="$!"
}

stop_checkpoint_loop() {
    local final_push="${1:-1}"
    if [ -n "${WIP_PID:-}" ]; then
        kill "$WIP_PID" 2>/dev/null || true
        wait "$WIP_PID" 2>/dev/null || true
        WIP_PID=""
    fi
    if [ "$final_push" = "1" ] && [ -n "${WIP_PHASE:-}" ]; then
        push_wip_checkpoint "$WIP_PHASE" || true
    fi
}

resume_wip_checkpoint() {
    local phase_id="$1"
    local target_name="${2:-}"
    [ -d "$TARGET_REPO/.git" ] || return 1
    # The checkpoint branch lives on the ops origin, whose credential the ops
    # clone holds, so fetch it there first and then read it by path.
    local cp_ref cp_sha base scoped_dir
    cp_ref="refs/heads/wip-cp/$phase_id"
    git -C "$OPS_ROOT" fetch -f origin "+refs/heads/wip/$phase_id:$cp_ref" >/dev/null 2>&1 || return 1
    cp_sha="$(git -C "$OPS_ROOT" rev-parse --verify --quiet "$cp_ref" 2>/dev/null || true)"
    [ -n "$cp_sha" ] || return 1
    if ! git -C "$TARGET_REPO" fetch -f --update-shallow "$OPS_ROOT" "$cp_ref" >/dev/null 2>&1; then
        return 1
    fi
    # Apply only the interrupted worker's delta onto current HEAD so we never
    # clobber commits landed by other parallel workers since `base`.
    base="$(git -C "$TARGET_REPO" log -1 --format=%s FETCH_HEAD 2>/dev/null | sed -n 's/.*base=\([0-9a-f]\{7,\}\).*/\1/p' | head -n 1 || true)"
    if [ -n "$base" ] && git -C "$TARGET_REPO" cat-file -e "${base}^{commit}" >/dev/null 2>&1; then
        if git -C "$TARGET_REPO" diff --binary "$base" FETCH_HEAD | git -C "$TARGET_REPO" apply --3way --whitespace=nowarn >/dev/null 2>&1; then
            git -C "$TARGET_REPO" reset -q >/dev/null 2>&1 || true
            log "RESUMED: Applied WIP delta (base=$base) from origin/wip/$phase_id"
            return 0
        fi
        # Clean up any partial hunks/conflict markers left by a failed --3way apply before scoped fallback
        git -C "$TARGET_REPO" reset -q >/dev/null 2>&1 || true
        git -C "$TARGET_REPO" checkout -- . >/dev/null 2>&1 || true
        git -C "$TARGET_REPO" clean -fd >/dev/null 2>&1 || true
    fi
    # Fallback when base is outside shallow depth or 3way apply conflicts:
    # scope checkout strictly to the phase's own package/app directory.
    scoped_dir=""
    if [ "$TRACK" = "pkg" ] && [ -n "$target_name" ]; then
        scoped_dir="packages/$target_name"
    elif [ "$TRACK" = "app" ] && [ -n "$target_name" ]; then
        scoped_dir="apps/$target_name"
    elif [ "$TRACK" = "gui" ] && [ -n "$target_name" ]; then
        scoped_dir="components/$target_name"
    fi
    if [ -n "$scoped_dir" ] && git -C "$TARGET_REPO" cat-file -e "FETCH_HEAD:$scoped_dir" >/dev/null 2>&1; then
        if git -C "$TARGET_REPO" checkout FETCH_HEAD -- "$scoped_dir" >/dev/null 2>&1; then
            git -C "$TARGET_REPO" show "FETCH_HEAD:.rbops_wip_review_${phase_id}.state" > "$TARGET_REPO/.rbops_wip_review_${phase_id}.state" 2>/dev/null || rm -f "$TARGET_REPO/.rbops_wip_review_${phase_id}.state"
            git -C "$TARGET_REPO" reset -q >/dev/null 2>&1 || true
            log "RESUMED: Restored scoped WIP directory ($scoped_dir) from origin/wip/$phase_id"
            return 0
        fi
    fi
    if [ "$TRACK" != "pkg" ] && [ "$TRACK" != "app" ] && git -C "$TARGET_REPO" read-tree --reset -u FETCH_HEAD >/dev/null 2>&1; then
        git -C "$TARGET_REPO" reset -q >/dev/null 2>&1 || true
        log "RESUMED: Restored interrupted WIP checkpoint from origin/wip/$phase_id"
        return 0
    fi
    return 1
}

mark_phase_status() {
    local phase_id="$1"
    local new_status="$2"
    local outcome_file="$LOG_DIR/${WORKER_ID}.outcome.json"
    python3 - "$OPS_ROOT/phases.json" "$phase_id" "$new_status" "$outcome_file" "${3:-}" "${4:-}" "${5:-}" <<'PY'
import json, os, sys
from pathlib import Path

path, pid, status, out_path, issue_num, issue_url, inc_attempt = sys.argv[1:8]
pfile = Path(path)
data = json.loads(pfile.read_text(encoding="utf-8"))

reopened = 0
attempts = 0
target_name = ""
concept_id = ""
phase_title = ""
for p in data.get("phases", []):
    if p.get("id") == pid:
        reopened = int(p.get("reopened_count") or 0)
        attempts = int(p.get("attempts") or 0)
        target_name = p.get("package") or p.get("app") or p.get("component") or pid
        concept_id = p.get("concept_id") or ""
        phase_title = p.get("title") or ""
        if inc_attempt == "inc_attempt":
            attempts += 1
            if attempts >= 9 and status == "pending":
                status = "needs_human"
        elif inc_attempt == "inc_defer":
            # An infra deferral is a model/provider problem, not a defect in the
            # target. It must never retire the phase: the old escalation to
            # blocked_infra removed 165 packages and 35 apps from the queue even
            # though their turn had simply hit a rate limit.
            p["deferred_attempts"] = int(p.get("deferred_attempts") or 0) + 1
        p["attempts"] = attempts
        p["status"] = status
        if issue_num:
            p["upstream_issue_number"] = int(issue_num)
        if issue_url:
            p["upstream_issue_url"] = issue_url
        break

data["pending"] = sum(1 for p in data.get("phases", []) if p.get("status") == "pending")
data["completed"] = sum(1 for p in data.get("phases", []) if p.get("status") == "completed")

pfile.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

outcome = {
    "phase_id": pid,
    "status": status,
    "inc": inc_attempt,
    "attempts": attempts,
    "deferred_attempts": int(next((x.get("deferred_attempts") or 0 for x in data.get("phases", []) if x.get("id") == pid), 0)),
    "reopened_count": reopened,
    "target_name": target_name,
    "concept_id": concept_id,
    "title": phase_title,
}
if issue_num:
    outcome["upstream_issue_number"] = int(issue_num)
if issue_url:
    outcome["upstream_issue_url"] = issue_url
if os.environ.get("RBOPS_ADD_SLICE") == "1":
    outcome["add_slice"] = True
    outcome["next_slice_goal"] = os.environ.get("RBOPS_NEXT_SLICE_GOAL", "")
if os.environ.get("RBOPS_DUPLICATE_OF"):
    outcome["duplicate_of"] = os.environ.get("RBOPS_DUPLICATE_OF")
if os.environ.get("RBOPS_LAND_PARTIAL") == "1":
    # Gate-green work whose adversarial review could not run because of provider
    # rate limits. Landing it keeps the work; the phase stays pending until a
    # review actually passes.
    outcome["land_partial"] = True
    outcome.pop("inc", None)
if os.environ.get("RBOPS_HARDENED_EXISTING"):
    outcome["hardened_existing"] = os.environ.get("RBOPS_HARDENED_EXISTING")
Path(out_path).write_text(json.dumps(outcome, indent=2) + "\n", encoding="utf-8")
PY
}

detect_core_blocker() {
    local target_name="$1"
    local phase_log="$2"
    local ledger="$TARGET_REPO/docs/ledger/${target_name}.md"
    if git -C "$TARGET_REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        if git -C "$TARGET_REPO" status --porcelain -- "docs/ledger/${target_name}.md" 2>/dev/null | grep -q . && grep -q "\[BLOCKED_BY_CORE\]" "$ledger" 2>/dev/null; then
            return 0
        fi
        if git -C "$TARGET_REPO" diff -U0 -- "docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md" 2>/dev/null | grep -E "^\+" | grep -vE "^\+\+\+" | grep -q "\[BLOCKED_BY_CORE\]"; then
            return 0
        fi
    fi
    if grep -qE "^[[:space:]]*BLOCKED_BY_CORE:" "$phase_log" 2>/dev/null; then
        return 0
    fi
    return 1
}

file_upstream_blocker_issue() {
    local phase_id="$1"
    local target_name="$2"
    local phase_title="$3"
    local phase_log="$4"
    local ops_slug="${OPS_REPO_SLUG:-rbl-os/ops}"
    local tag_key="${ops_slug}:${phase_id}"
    local ledger="$TARGET_REPO/docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md"

    local snippet
    snippet="$(grep -F "[BLOCKED_BY_CORE]" "$ledger" 2>/dev/null | grep -F "$target_name" | tail -n 3 || true)"
    [ -n "$snippet" ] || snippet="$(tail -n 30 "$phase_log" 2>/dev/null || echo 'See downstream worker logs.')"

    local token="${UPSTREAM_ISSUE_TOKEN:-${GH_PAT:-${GITHUB_TOKEN:-}}}"
    if ! command -v gh >/dev/null 2>&1 || [ -z "$token" ]; then
        log "WARN: Unable to query/create authorss81/rbops issue (missing gh or token)."
        return 0
    fi

    local existing_json existing_num existing_url
    existing_json=$(GH_TOKEN="$token" gh issue list -R "authorss81/rbops" --state open --search "${tag_key} in:title" --limit 5 --json number,url 2>/dev/null || echo '[]')
    existing_num=$(printf '%s' "$existing_json" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d[0]['number'] if d else '')" 2>/dev/null || true)
    existing_url=$(printf '%s' "$existing_json" | python3 -c "import json,sys; d=json.load(sys.stdin); print(d[0]['url'] if d else '')" 2>/dev/null || true)
    if [ -n "$existing_num" ]; then
        printf '%s|%s\n' "$existing_num" "$existing_url"
        return 0
    fi

    local issue_title issue_body created_url created_num
    issue_title="[BLOCKED_BY_CORE] ${tag_key} (${target_name}) — ${phase_title}"
    issue_title="${issue_title:0:180}"
    issue_body=$(cat <<EOF_ISSUE
Automated upstream blocker filed by ${ops_slug}.

- Downstream Ops: ${ops_slug}
- Downstream Phase: ${phase_id}
- Target Component: ${target_name}
- Title: ${phase_title}

### Ledger / Minimal Reproduction Snippet
\`\`\`
${snippet}
\`\`\`
EOF_ISSUE
)
    created_url=$(GH_TOKEN="$token" gh issue create -R "authorss81/rbops" --title "$issue_title" --body "$issue_body" 2>/dev/null || true)
    if [ -n "$created_url" ]; then
        created_num="${created_url##*/}"
        printf '%s|%s\n' "$created_num" "$created_url"
    fi
}

build_prompt() {
    local phase_id="$1"
    python3 - "$OPS_ROOT/phases.json" "$phase_id" "$TRACK" "$TARGET_REPO" "${RB_PKG_DIR:-}" <<'PY'
import json, pathlib, sys

path, pid, track, target_repo, rb_pkg_dir = sys.argv[1:6]
with open(path, "r", encoding="utf-8") as fh:
    data = json.load(fh)

phase = next(p for p in data.get("phases", []) if p.get("id") == pid)
target = phase.get("package") or phase.get("app") or phase.get("component") or pid
title = phase.get("title", "")
goal = phase.get("goal", title)
accept = "\n".join("- " + a for a in phase.get("accept", []))

def find_similar_pkgs(name: str) -> list[str]:
    if track != "pkg" or phase.get("is_hardening"):
        return []
    pkg_src = pathlib.Path(target_repo) / "packages" / name / "src"
    if pkg_src.exists():
        return []
    prefixes = ("ai_", "cli_", "crypto_", "data_", "math_", "media_", "net_", "sys_", "web_", "stats_")
    stops = {"parse", "parser", "codec", "match", "hash", "checksum", "sim", "similarity", "encode", "decode", "validate", "util", "utils", "sieve"}
    def tokens(s: str) -> set[str]:
        low = s.lower()
        for pre in prefixes:
            if low.startswith(pre):
                low = low[len(pre):]
                break
        out = set()
        for t in low.split("_"):
            if not t or t in stops:
                continue
            if len(t) > 3 and t.endswith("s"):
                t = t[:-1]
            out.add(t)
        return out
    t_toks = tokens(name)
    if not t_toks:
        return []
    existing: set[str] = set()
    pdir = pathlib.Path(target_repo) / "packages"
    if pdir.is_dir():
        existing.update(p.name for p in pdir.iterdir() if p.is_dir())
    if rb_pkg_dir:
        idir = pathlib.Path(rb_pkg_dir) / "index"
        if idir.is_dir():
            existing.update(p.stem for p in idir.glob("*.json"))
    scored = []
    for cand in sorted(existing):
        if cand == name:
            continue
        c_toks = tokens(cand)
        if not c_toks:
            continue
        inter = len(t_toks & c_toks)
        if inter == 0:
            continue
        score = inter / len(t_toks | c_toks)
        if score >= 0.5 or t_toks == c_toks:
            scored.append((score, cand))
    scored.sort(key=lambda x: (-x[0], x[1]))
    return [c for _, c in scored[:3]]

sim_cands = find_similar_pkgs(target)
in_prog_pkgs = {p.get("package") for p in data.get("phases", []) if p.get("status") == "in_progress" and p.get("package")}
sim_block = ""
if sim_cands:
    sim_list = ", ".join(
        f"{c} [IN_PROGRESS BY ANOTHER WORKER — DO NOT HARDEN]" if c in in_prog_pkgs else c
        for c in sim_cands
    )
    sim_block = (
        f"\nFAST SIMILAR-PACKAGE CHECK (<= 15 min budget, do NOT scan all packages):\n"
        f"Pre-flight stem search found existing candidate(s): {sim_list}\n"
        f"1. Quickly inspect ONLY their README.md and src/ function signatures (under 15 minutes).\n"
        f"2. If they solve a genuinely distinct problem/trade-off, implement packages/{target} normally.\n"
        f"3. If an existing candidate <existing> already performs the same work:\n"
        f"   - Do NOT create a duplicate packages/{target} directory.\n"
        f"   - If <existing> is marked [IN_PROGRESS BY ANOTHER WORKER], do NOT modify or harden it (to avoid worker collisions): print `SIMILAR_EXISTS_SKIP: <existing>` on its own line so this phase closes and you immediately pick the next package.\n"
        f"   - Option A (if <existing> is NOT in_progress and has <3 slices or gaps): harden packages/<existing>/ (preserve existing APIs/tests, add edge cases/tests, verify `rb test packages/<existing>/tests/<existing>_test.rb` passes), then print `SIMILAR_EXISTS_HARDENED: <existing>` on its own line.\n"
        f"   - Option B (if <existing> is already complete/hardened): make no duplicate files and print `SIMILAR_EXISTS_SKIP: <existing>` on its own line so this phase closes immediately.\n"
    )

if track == "pkg":
    print(f'''Implement pure-Redblue package '{target}' ({pid}): {title}.
Goal: {goal}
{sim_block}Layout in current repo (use canonical `.rbl` for new files; `.rb` remains supported for existing packages):
- packages/{target}/package.json (name, version, description, author, license, main)
- packages/{target}/rb.toml ([package] name, version, description, license, concept_id = '{phase.get("concept_id", "")}')
- packages/{target}/README.md
- packages/{target}/src/{target}.rbl (or modular files imported cleanly)
- packages/{target}/tests/{target}_test.rbl (nominal + edge/failure assertions using Redblue `test ... expect ... to be ... end`)
Acceptance criteria:
{accept}
Rules:
1. Pure Redblue syntax only. Zero C/Rust FFI shims, zero placeholders/TODOs.
2. Prefer porting battle-proven MIT/Apache-2.0/BSD/ISC packages (crates.io, PyPI, Go, npm, C) with attribution in rb.toml.
3. If packages/{target}/src/ already exists, preserve all existing working code/tests (never delete) and extend/harden with real-world edge cases. Assume the architecture and implementation have flaws: actively hunt for architectural loopholes and known historical pitfalls/CVEs from other languages (C, Rust, Python, JS, Go, Ruby) that could similarly affect .rbl (integer/float overflow & precision, UTF-8 vs byte indexing, module/builtin shadowing, path traversal, ReDoS/unbounded loops, NaN/Inf/nil/empty inputs, aliasing/mutation, off-by-one), write failing tests exposing them, and fix both code and tests.
4. Run `rb test` on packages/{target}/tests/ and verify exit code 0.
5. If blocked by missing Redblue compiler/stdlib support, log `[BLOCKED_BY_CORE]` in docs/ledger/{target}.md (do not edit shared OUT_OF_SCOPE_FINDINGS_LEDGER.md) and stop.''')
elif track == "app":
    print(f'''Implement Redblue application '{target}' ({pid}): {title}.
Goal: {goal}
Layout in current repo (use canonical `.rbl` for new files; `.rb` remains supported for existing apps):
- apps/{target}/package.json or rb.toml
- apps/{target}/README.md
- apps/{target}/src/{target}.rbl (plus helper modules)
- apps/{target}/tests/{target}_test.rbl (thorough unit & integration assertions)
Acceptance criteria:
{accept}
Rules:
1. Write clean, idiomatic pure Redblue code without stubs or placeholders; prefer porting proven MIT/Apache-2.0/BSD/ISC designs.
2. If apps/{target}/src/ already exists, READ its existing implementation first, preserve all working features/tests (never delete), and add the new production-hardening features + edge-case tests. Assume the architecture and implementation have flaws: actively hunt for architectural loopholes and known historical pitfalls/CVEs from other languages (C, Rust, Python, JS, Go, Ruby) that could similarly affect .rbl (integer/float overflow & precision, UTF-8 vs byte indexing, module/builtin shadowing, path traversal, ReDoS/unbounded loops, NaN/Inf/nil/empty inputs, aliasing/mutation, off-by-one), write failing tests exposing them, and fix both code and tests.
3. Verify all tests pass using `rb test`.
4. If blocked by missing core language/stdlib functionality, record `[BLOCKED_BY_CORE]` in docs/ledger/{target}.md (do not edit shared OUT_OF_SCOPE_FINDINGS_LEDGER.md).''')
elif track == "gui":
    print(f'''Build or harden pure-Redblue GUI component '{target}' ({pid}): {title}.
Goal: {goal}
Deliverables inside target-repo:
- components/{target}/rb.toml (name, version, description, license = "MIT", targets = ["tui", "rbos-fb", "wasm"])
- components/{target}/README.md
- components/{target}/src/{target}.rbl (plus helper modules)
- components/{target}/tests/{target}_test.rbl (thorough unit, layout/state edge-case, and integration assertions)
Acceptance criteria:
{accept}
Rules:
1. Write clean, idiomatic pure Redblue (.rbl) code without stubs or placeholders; support headless/TUI, rbos framebuffer, or WASM command-stream targets cleanly.
2. If components/{target}/src/ already exists, READ its existing implementation first, preserve all working features/tests, and add hardening + edge-case tests (overflow, NaN/Inf/nil/empty inputs, UTF-8 vs byte indexing, zero-size/negative rects, unbounded loops, aliasing/mutation).
3. Verify all tests pass using `rb test`.
4. If genuinely blocked by a missing native windowing/GPU/runtime primitive in Redblue, record `[BLOCKED_BY_CORE]` in docs/ledger/{target}.md (do not edit shared OUT_OF_SCOPE_FINDINGS_LEDGER.md).''')
elif track == "rbos":
    tier = phase.get("tier", 1)
    layer = phase.get("layer", 1)
    print(f'''Implement Redblue Sovereign OS phase '{pid}' (component: {target}, Tier {tier}, Layer {layer}): {title}.
Goal: {goal}
Acceptance criteria:
{accept}
Tier Guidelines:
- Tier 1 phases live in `sim/src/` and `sim/tests/` written in pure Redblue and executed via `rb test` / `rb run`.
- Tier 2 phases implement Layer {layer} in `kernel/`, `fs/`, `userland/`, `desktop/`, `Makefile`, and `tests/headless_qemu/` with headless QEMU serial assertions (`qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot`).
Rules:
1. No stubs, placeholders, or fake assertions.
2. If blocked by missing compiler/runtime capability needed for Tier 2, document `[BLOCKED_BY_CORE]` in docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md with a minimal reproduction.''')
else:
    print(f'''Implement verified Lean 4 + Redblue component '{target}' ({pid}): {title}.
Goal: {goal}
Requirements:
1. Write a real, sorry-free Lean 4 proof in `lean/{target}.lean` verified by `lean` (no `sorry` or `admit`).
2. Translate/integrate it in `theorems/{target}.rbl`, `modules/`, and `tests/{target}_test.rbl` (and wire into `run_tests.rb` / `tests/run.rb`, or `.rbl` equivalents). Use `.rbl` for all new Redblue files.
Acceptance criteria:
{accept}
Verify both `lean lean/{target}.lean` and `rb run run_tests.rb` pass without stubs or placeholders.''')
PY
}

run_phase() {
    local phase_id="$1"
    local target_name phase_title
    target_name=$(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); p=next(x for x in d['phases'] if x['id']==sys.argv[2]); print(p.get('package') or p.get('app') or p.get('component') or sys.argv[2])" "$OPS_ROOT/phases.json" "$phase_id")
    phase_title=$(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); p=next(x for x in d['phases'] if x['id']==sys.argv[2]); print(p.get('title') or sys.argv[2])" "$OPS_ROOT/phases.json" "$phase_id")

    log "=== Starting Phase $phase_id ($target_name) in $TARGET_REPO ==="
    local phase_log="$LOG_DIR/$phase_id.log"
    : > "$phase_log"

    # Package track CAS lease reservation if writable rb-pkg checkout exists
    if [ "$TRACK" = "pkg" ] && [ ! -d "$TARGET_REPO/packages/$target_name/src" ] && [ -x "$RB_PKG_DIR/scripts/claim_lease.sh" ] && git -C "$RB_PKG_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        "$RB_PKG_DIR/scripts/claim_lease.sh" "$target_name" "${ORG_NAME:-unknown}" "$WORKER_ID" || {
            log "WARN: CAS lease reservation did not succeed (may be read-only clone or already claimed)."
        }
    fi

    local resumed_wip="0"
    local skip_build="0"
    local is_harden
    is_harden=$(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); p=next(x for x in d['phases'] if x['id']==sys.argv[2]); print('1' if p.get('is_hardening') else '0')" "$OPS_ROOT/phases.json" "$phase_id" 2>/dev/null || echo 0)
    if resume_wip_checkpoint "$phase_id" "$target_name"; then
        resumed_wip="1"
        if [ "$is_harden" != "1" ] && "$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO" >/dev/null 2>&1; then
            skip_build="1"
            log "RESUMED: WIP checkpoint already passes verify.sh — skipping build turn and entering review/fix!"
        fi
    fi

    local prompt_msg
    prompt_msg="Be fast: inspect each file at most once, then write the implementation and tests with the edit/write tools. Do not narrate, do not restate this prompt, and finish well inside the phase budget.

$(build_prompt "$phase_id")"
    if [ "$resumed_wip" = "1" ]; then
        prompt_msg="RESUMED WORK from wip/${phase_id}: Existing files from an interrupted attempt are already in the workspace. Inspect them, preserve valid passing code/tests, and finish any remaining requirements and review fixes.

${prompt_msg}"
    fi

    trap 'stop_checkpoint_loop 1' EXIT INT TERM
    start_checkpoint_loop "$phase_id"

    local build_rc=0
    local start_fp
    start_fp="$(tree_fingerprint)"
    if [ "$skip_build" = "1" ]; then
        log "RESUMED: entering adversarial review/fix directly."
    elif toolchain_ok; then
        RBOPS_AGENT_ROLE=build run_agent "$IMPL_MODELS" "$phase_log" "$prompt_msg" --dir "$TARGET_REPO" || {
            build_rc=$?
            log "Synthesis turn ended with non-zero status; checking verification gate."
        }
    else
        log "[DRY-RUN] Toolchain not authenticated; skipping live LLM synthesis."
    fi

    local dup_of="" hardened_existing=""
    if [ "$TRACK" = "pkg" ]; then
        local sim_skip sim_harden
        sim_skip="$(grep -Eo 'SIMILAR_EXISTS_SKIP:[[:space:]]*[a-zA-Z0-9_-]+' "$phase_log" 2>/dev/null | tail -n 1 | sed 's/SIMILAR_EXISTS_SKIP:[[:space:]]*//' || true)"
        sim_harden="$(grep -Eo 'SIMILAR_EXISTS_HARDENED:[[:space:]]*[a-zA-Z0-9_-]+' "$phase_log" 2>/dev/null | tail -n 1 | sed 's/SIMILAR_EXISTS_HARDENED:[[:space:]]*//' || true)"
        if [ -n "$sim_skip" ] && [ "$sim_skip" != "$target_name" ] && [ -d "$TARGET_REPO/packages/$sim_skip/src" ]; then
            rm -rf "$TARGET_REPO/packages/$target_name" 2>/dev/null || true
            log "SIMILAR_EXISTS_SKIP: '$target_name' duplicates '$sim_skip' — closing cleanly without duplicate."
            RBOPS_DUPLICATE_OF="$sim_skip" mark_phase_status "$phase_id" "skipped_duplicate"
            stop_checkpoint_loop 0
            trap - EXIT INT TERM
            return 0
        elif [ -n "$sim_harden" ] && [ "$sim_harden" != "$target_name" ] && [ -d "$TARGET_REPO/packages/$sim_harden/src" ]; then
            local target_in_prog="0"
            git -C "$OPS_ROOT" fetch origin main >/dev/null 2>&1 || true
            target_in_prog=$(python3 - "$OPS_ROOT" "$sim_harden" "${WORKER_ID:-}" <<'PY'
import json, subprocess, sys
from pathlib import Path
ops_root, pkg, wid = sys.argv[1:4]
raw = ""
try:
    raw = subprocess.check_output(["git", "-C", ops_root, "show", "origin/main:phases.json"], text=True, stderr=subprocess.DEVNULL)
except Exception:
    p = Path(ops_root) / "phases.json"
    if p.exists():
        raw = p.read_text(encoding="utf-8")
if raw:
    data = json.loads(raw)
    for ph in data.get("phases", []):
        if ph.get("package") == pkg and ph.get("status") == "in_progress" and ph.get("claimed_by") != wid:
            print("1")
            sys.exit(0)
print("0")
PY
            )
            rm -rf "$TARGET_REPO/packages/$target_name" 2>/dev/null || true
            if [ "$target_in_prog" = "1" ]; then
                git -C "$TARGET_REPO" checkout -- "packages/$sim_harden" 2>/dev/null || true
                git -C "$TARGET_REPO" clean -fd "packages/$sim_harden" 2>/dev/null || true
                log "SIMILAR_EXISTS_SKIP: '$target_name' duplicates '$sim_harden' (currently in_progress by another worker) — refusing conflicting hardening; closing so worker picks next pkg."
                RBOPS_DUPLICATE_OF="$sim_harden" mark_phase_status "$phase_id" "skipped_duplicate"
                stop_checkpoint_loop 0
                trap - EXIT INT TERM
                return 0
            fi
            log "SIMILAR_EXISTS_HARDENED: '$target_name' duplicates '$sim_harden' — gating & hardening existing '$sim_harden'."
            dup_of="$sim_harden"
            hardened_existing="$sim_harden"
            target_name="$sim_harden"
        fi
    fi

    sweep_scratch() {
        local base removed=0 f
        case "$TRACK" in
            pkg) base="$TARGET_REPO/packages/$target_name" ;;
            gui) base="$TARGET_REPO/components/$target_name" ;;
            *)   base="$TARGET_REPO/apps/$target_name" ;;
        esac
        [ -d "$base" ] || return 0
        while IFS= read -r f; do
            [ -n "$f" ] || continue
            rm -f "$f" && removed=$((removed + 1))
        done < <(find "$base" -type f \( -name '_dbg*' -o -name '_tmp*' -o -name 'scratch*'             -o -name 'tmp_*' -o -name 'probe*' -o -name '*.orig' -o -name '*.rej'             -o -name '*~' -o -name '.DS_Store' \) 2>/dev/null)
        while IFS= read -r f; do
            [ -n "$f" ] || continue
            if [ ! -s "$f" ]; then
                rm -f "$f" && removed=$((removed + 1))
            fi
        done < <(find "$base/src" "$base/tests" -type f \( -name '*.rbl' -o -name '*.rb' \) 2>/dev/null)
        if [ "$removed" -gt 0 ]; then
            log "HYGIENE: removed $removed scratch/empty file(s) under $(basename "$base") before the gate."
        fi
        return 0
    }

    sweep_scratch
    if [ "${build_rc:-0}" -ne 0 ] && { [ "${QUOTA_HIT:-0}" -eq 1 ] || grep -q "quota/rate limit hit on" "$phase_log" 2>/dev/null; }; then
        log "DEFERRED_QUOTA: build hit quota/rate limit; skipping gate/review on exhausted VM to checkpoint WIP and respawn immediately."
        mark_phase_status "$phase_id" "pending" "" "" "inc_defer"
        stop_checkpoint_loop 1
        trap - EXIT INT TERM
        return 1
    fi
    log "[GATE 1] Running delta verification gate for $target_name..."
    local gate_ok=0
    "$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO" && gate_ok=1 || gate_ok=0

    # Always run adversarial review (just like rbops) even when Gate 1 passes,
    # to catch shallow code, missing edge cases, and production-readiness gaps.
    local round=1
    local max_rounds=3
    local review_clean=0
    local review_failed=0
    local last_rlog=""
    local wip_review_file="$TARGET_REPO/.rbops_wip_review_${phase_id}.state"
    while [ "$round" -le "$((max_rounds + 1))" ]; do
        local rlog="$LOG_DIR/$phase_id.review.$round.log"
        last_rlog="$rlog"
        local used_saved_review=0
        if [ -s "$wip_review_file" ]; then
            local saved_round
            saved_round="$(head -n 1 "$wip_review_file" | sed -n 's/^ROUND=//p' || true)"
            if [ -n "$saved_round" ] && [ "$saved_round" -ge "$round" ] && [ "$saved_round" -le "$max_rounds" ]; then
                round="$saved_round"
                rlog="$LOG_DIR/$phase_id.review.$round.log"
                last_rlog="$rlog"
                tail -n +2 "$wip_review_file" > "$rlog"
                used_saved_review=1
                log "RESUMED: Using saved review findings from round $round — skipping redundant review and running fix directly!"
            else
                rm -f "$wip_review_file"
            fi
        fi
        if [ "$used_saved_review" -eq 0 ]; then
            log "[REVIEW/FIX ROUND $round/$max_rounds] Auditing $target_name..."
            : > "$rlog"
            local review_req="Be fast: inspect only the target's src/ and tests/, make at most 10 tool calls, and reply with findings immediately (no narration). Adversarial hacker/security & edge-case review round $round for '$target_name' ($phase_id): assume the architecture has flaws and act as an adversarial senior reviewer (think like a hacker trying to break it). Actively hunt for architectural loopholes and known historical pitfalls/CVEs from C, Rust, Python, JS, Go, and Ruby that could similarly affect .rbl — check path traversal, injection, DoS/unbounded loops/ReDoS, integer/float overflow & precision, UTF-8 vs byte indexing, module/builtin shadowing, malformed/empty/nil/NaN/unicode inputs, constant-time/crypto safety, aliasing/mutation, error paths, and fake tests. Cite exact file:line for every [BLOCKER]/[MAJOR] fix needed in src/ or tests/; only end with 'VERDICT: CLEAN' if truly production-ready with zero edge-case gaps. If after your audit this target still needs another dedicated hardening slice to reach world-class production quality (even at slice 3+), include a line 'NEEDS_MORE_SLICES: <concise goal for next slice>'."
            if toolchain_ok; then
                if ! RBOPS_AGENT_ROLE=review run_agent "$REVIEW_MODELS" "$rlog" "$review_req" --dir "$TARGET_REPO"; then
                    log "REVIEW_FAILED: Review round $round failed across all models."
                    review_failed=1
                    break
                fi
            else
                review_clean=1
                break
            fi
            if grep -q "VERDICT: CLEAN" "$rlog" 2>/dev/null && "$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO"; then
                rm -f "$wip_review_file"
                review_clean=1
                break
            fi
            if ! grep -qiE '(\*\*|\[)(BLOCKER|CRITICAL|MAJOR)(\*\*|\])' "$rlog" 2>/dev/null; then
                if grep -qiE '(\*\*|\[)(MINOR|STYLE)(\*\*|\])' "$rlog" 2>/dev/null && "$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO"; then
                    log "REVIEW_CLEAN: Round $round reported only [MINOR]/[STYLE] findings and verify.sh passes."
                    rm -f "$wip_review_file"
                    review_clean=1
                    break
                fi
                log "REVIEW_INVALID: Review round $round produced neither VERDICT: CLEAN nor [BLOCKER]/[CRITICAL]/[MAJOR] findings."
                review_failed=1
                break
            fi
            if [ "$round" -gt "$max_rounds" ]; then
                log "REVIEW_MAX_ROUNDS: Verification-only round $((max_rounds + 1)) still found issues."
                break
            fi
            {
                echo "ROUND=$round"
                tail -n 60 "$rlog" 2>/dev/null || true
            } > "$wip_review_file"
        fi
        local before_fp after_fp
        before_fp="$(tree_fingerprint)"
        local gate_out
        gate_out=$("$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO" 2>&1 | tail -n 40 || true)
        local fix_msg="Be fast: apply every fix and write files immediately; do not narrate or re-read unchanged files. Fix all review findings and add missing edge-case tests/hardening for '$target_name' ($phase_id) without deleting existing working functionality:
$gate_out
$(tail -n 40 "$rlog" 2>/dev/null || true)
Ensure ops-core/verify.sh $target_name exits 0 cleanly."
        RBOPS_AGENT_ROLE=build run_agent "$IMPL_MODELS" "$phase_log" "$fix_msg" --dir "$TARGET_REPO" || true
        after_fp="$(tree_fingerprint)"
        if [ "$before_fp" = "$after_fp" ]; then
            log "REVIEW_NOOP: Fix round $round did not modify any files in $TARGET_REPO — refusing silent pass."
            break
        fi
        rm -f "$wip_review_file"
        round=$((round + 1))
    done

    if [ "$review_clean" -ne 1 ] && { [ "$review_failed" -eq 1 ] || grep -qiE '(\*\*|\[)(BLOCKER|CRITICAL|MAJOR)(\*\*|\])' "${last_rlog:-/dev/null}" 2>/dev/null; }; then
        log "FAILURE: Phase $phase_id ($target_name) has unresolved [BLOCKER]/[CRITICAL]/[MAJOR] or failed review; refusing to ship."
        local end_fp
        end_fp="$(tree_fingerprint)"
        if [ "$review_failed" -eq 1 ] || [ "$end_fp" = "${start_fp:-}" ] || [ "${QUOTA_HIT:-0}" -eq 1 ] || grep -q "quota/rate limit hit on" "$phase_log" 2>/dev/null; then
            # A reviewer that failed to run (or a turn that wrote nothing) is an
            # infrastructure signal, not a defect in the target. Counting it as an
            # attempt retired whole packages after three model hiccups.
            if [ "$review_failed" -eq 1 ] && "$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO" >/dev/null 2>&1; then
                log "REVIEW_UNAVAILABLE: the gate is green but no reviewer model could run (rate/quota). Landing the verified work and keeping the phase pending for the review."
                RBOPS_LAND_PARTIAL=1 mark_phase_status "$phase_id" "pending" "" "" "inc_defer"
            else
                log "DEFERRED_INFRA: review did not run cleanly or the turn wrote nothing; recording infra deferral instead of a failed attempt."
                mark_phase_status "$phase_id" "pending" "" "" "inc_defer"
            fi
        else
            mark_phase_status "$phase_id" "pending" "" "" "inc_attempt"
        fi
        stop_checkpoint_loop 1
        trap - EXIT INT TERM
        return 1
    fi

    if "$SCRIPT_DIR/verify.sh" "$target_name" "$TARGET_REPO"; then
        log "SUCCESS: Phase $phase_id ($target_name) passed verification gate!"
        local add_slice_flag="0" next_slice_goal=""
        if [ -n "${last_rlog:-}" ] && grep -qi 'NEEDS_MORE_SLICES:' "$last_rlog" 2>/dev/null; then
            add_slice_flag="1"
            next_slice_goal="$(grep -i 'NEEDS_MORE_SLICES:' "$last_rlog" | tail -n 1 | sed 's/.*NEEDS_MORE_SLICES:[[:space:]]*//I' | head -c 300)"
            log "Reviewer requested follow-up slice for $target_name: $next_slice_goal"
        fi
        RBOPS_ADD_SLICE="$add_slice_flag" RBOPS_NEXT_SLICE_GOAL="$next_slice_goal" RBOPS_DUPLICATE_OF="$dup_of" RBOPS_HARDENED_EXISTING="$hardened_existing" mark_phase_status "$phase_id" "completed"
        stop_checkpoint_loop 0
        trap - EXIT INT TERM
        return 0
    elif detect_core_blocker "$target_name" "$phase_log"; then
        local reopened_now issue_info issue_num issue_url
        reopened_now=$(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); p=next(x for x in d['phases'] if x['id']==sys.argv[2]); print(int(p.get('reopened_count') or 0))" "$OPS_ROOT/phases.json" "$phase_id")
        if [ "$reopened_now" -ge 2 ]; then
            log "BLOCKED_PERMANENT: Phase $phase_id ($target_name) still blocked after $reopened_now upstream resolutions."
            mark_phase_status "$phase_id" "blocked_permanent"
            stop_checkpoint_loop 0
            trap - EXIT INT TERM
            return 0
        fi
        issue_info="$(file_upstream_blocker_issue "$phase_id" "$target_name" "$phase_title" "$phase_log" || true)"
        issue_num="${issue_info%%|*}"
        issue_url="${issue_info#*|}"
        [ "$issue_url" != "$issue_info" ] || issue_url=""
        log "DEFERRED_UPSTREAM: Phase $phase_id skipped pending upstream fix ($issue_num). Other packages will continue."
        mark_phase_status "$phase_id" "deferred_upstream" "$issue_num" "$issue_url"
        stop_checkpoint_loop 0
        trap - EXIT INT TERM
        return 0
    else
        local end_fp
        end_fp="$(tree_fingerprint)"
        if { [ "${build_rc:-0}" -ne 0 ] && [ "$gate_ok" -eq 0 ] && [ "$end_fp" = "${start_fp:-}" ]; } || [ "${QUOTA_HIT:-0}" -eq 1 ] || grep -q "quota/rate limit hit on" "$phase_log" 2>/dev/null; then
            log "DEFERRED_INFRA: All models exhausted with no workspace changes; recording infra deferral."
            mark_phase_status "$phase_id" "pending" "" "" "inc_defer"
        else
            log "FAILURE: Phase $phase_id ($target_name) failed verification gate; recording attempt."
            mark_phase_status "$phase_id" "pending" "" "" "inc_attempt"
        fi
        stop_checkpoint_loop 1
        trap - EXIT INT TERM
        return 1
    fi
}

case "$MODE" in
    select)
        select_phase
        ;;
    run)
        PHASE="${2:-}"
        [ -n "$PHASE" ] || { echo "Usage: $0 run <phase-id>" >&2; exit 1; }
        run_phase "$PHASE"
        ;;
    tick)
        rc=0
        PHASE=$(select_phase) || rc=$?
        if [ "$rc" -eq 0 ] && [ -n "$PHASE" ]; then
            run_phase "$PHASE"
        else
            log "Tick completed without eligible phase (rc=$rc)."
        fi
        ;;
    *)
        echo "Usage: $0 {select|run <phase-id>|tick}" >&2
        exit 1
        ;;
esac
