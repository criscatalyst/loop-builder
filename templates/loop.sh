#!/usr/bin/env bash
# loop.sh — the portable Ralph-style engine for /loop-builder.
# Feeds PROMPT_<mode>.md to the Claude CLI in a fresh context each iteration,
# until IMPLEMENTATION_PLAN.md is marked done or max-iterations is reached.
#
# Survives usage-limit exhaustion: when the CLI reports you are out of quota,
# the loop parses the reset time out of the error, sleeps until then, and picks
# the same task back up — without burning an iteration. An unattended overnight
# run no longer dies at the first limit and idles until you wake up.
#
# Usage:
#   ./loop.sh plan               # run PLANNING once, then exit
#   ./loop.sh build              # run BUILDING loop (default), 15 iterations max
#   ./loop.sh build 30           # BUILDING loop, 30 iterations max
#
# Environment:
#   LOOP_NOTIFY_CMD   optional command invoked as: "$LOOP_NOTIFY_CMD" "<message>"
#                     Called on pause, resume, completion and give-up. Wire it to
#                     Telegram/Slack/ntfy. Failures are swallowed on purpose.
#   LOOP_MAX_WAIT_H   max TOTAL hours the loop may spend waiting on quota (default 24)
#   LOOP_BLIND_WAIT_M minutes to wait when a limit is detected but the reset time
#                     cannot be parsed (default 30)
#
# Requires: the `claude` CLI on PATH, and a git-tracked directory (checkpoints).
set -euo pipefail

LOOP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-build}"            # plan | build
MAX="${2:-15}"                # max iterations (safety net)
PROMPT="PROMPT_${MODE}.md"
LOG="$LOOP_DIR/loop.log"
NAME="$(basename "$LOOP_DIR")"

MAX_WAIT_SECONDS=$(( ${LOOP_MAX_WAIT_H:-24} * 3600 ))
BLIND_WAIT_SECONDS=$(( ${LOOP_BLIND_WAIT_M:-30} * 60 ))
waited_total=0

if [[ ! -f "$LOOP_DIR/$PROMPT" ]]; then
  echo "Missing $PROMPT in $LOOP_DIR" >&2; exit 1
fi
command -v claude >/dev/null || { echo "claude CLI not found on PATH" >&2; exit 1; }

say() {  # timestamped line, to stdout and the log
  printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" | tee -a "$LOG"
}

notify() {  # best-effort external notification; never breaks the loop
  [[ -n "${LOOP_NOTIFY_CMD:-}" ]] || return 0
  "$LOOP_NOTIFY_CMD" "$1" >/dev/null 2>&1 || true
}

# ── Quota handling ───────────────────────────────────────────────────────────

is_limit_error() {  # does this output look like exhausted quota?
  printf '%s' "$1" | grep -qiE \
    'usage limit|rate.?limit|limit (will )?reset|quota (exceeded|exhausted)|too many requests|\b429\b'
}

# HH MM (24h) → epoch in the future: today if still ahead, otherwise tomorrow.
# Handles both BSD (macOS) and GNU date.
hhmm_to_epoch() {
  local hh="$1" mm="$2" now target
  now=$(date '+%s')
  target=$(date -j -f '%Y-%m-%d %H:%M:%S' "$(date '+%Y-%m-%d') ${hh}:${mm}:00" '+%s' 2>/dev/null) \
    || target=$(date -d "$(date '+%Y-%m-%d') ${hh}:${mm}:00" '+%s' 2>/dev/null) \
    || return 1
  (( target <= now )) && target=$(( target + 86400 ))
  printf '%s' "$target"
}

# Best-effort extraction of the reset moment. Echoes an epoch, or fails.
extract_reset_epoch() {
  local text="$1" ep hh mm ampm raw

  # 1) explicit epoch in a JSON error body: "resetsAt": 1783811654 (secs or ms)
  ep=$(printf '%s' "$text" \
       | grep -oiE '"?resets?_?at"?[[:space:]]*[:=][[:space:]]*"?[0-9]{10,13}' \
       | grep -oE '[0-9]{10,13}' | head -1 || true)
  if [[ -n "$ep" ]]; then
    (( ${#ep} > 10 )) && ep=$(( ep / 1000 ))
    printf '%s' "$ep"; return 0
  fi

  # 2) ISO-ish timestamp: 2026-07-28T04:30
  raw=$(printf '%s' "$text" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}[T ][0-9]{2}:[0-9]{2}' | head -1 || true)
  if [[ -n "$raw" ]]; then
    ep=$(date -j -f '%Y-%m-%dT%H:%M' "${raw/ /T}" '+%s' 2>/dev/null \
         || date -d "${raw/T/ }" '+%s' 2>/dev/null || true)
    [[ -n "$ep" ]] && { printf '%s' "$ep"; return 0; }
  fi

  # 3) human phrasing: "reset at 4:30am", "resets at 04:30", "available again at 4pm",
  #    "try again at 23:15", or just "…limit reached, 4:30am".
  raw=$(printf '%s' "$text" \
        | grep -oiE '(reset[s]?|available|try again|until|back at)[^0-9]{0,20}[0-9]{1,2}(:[0-9]{2})?[[:space:]]*(am|pm)?' | head -1 || true)
  # last resort: any clock-looking token in a message we already know is a limit error
  [[ -z "$raw" ]] && raw=$(printf '%s' "$text" \
        | grep -oiE '[0-9]{1,2}:[0-9]{2}[[:space:]]*(am|pm)?|[0-9]{1,2}[[:space:]]*(am|pm)' | head -1 || true)
  if [[ -n "$raw" ]]; then
    hh=$(printf '%s' "$raw" | grep -oE '[0-9]{1,2}(:[0-9]{2})?' | head -1)
    mm='00'
    [[ "$hh" == *:* ]] && { mm="${hh#*:}"; hh="${hh%%:*}"; }
    ampm=$(printf '%s' "$raw" | grep -oiE '(am|pm)' | head -1 | tr '[:upper:]' '[:lower:]' || true)
    hh=$(( 10#$hh ))
    [[ "$ampm" == 'pm' ]] && (( hh < 12 )) && hh=$(( hh + 12 ))
    [[ "$ampm" == 'am' ]] && (( hh == 12 )) && hh=0
    (( hh > 23 )) && return 1
    hhmm_to_epoch "$(printf '%02d' "$hh")" "$mm" && return 0
  fi

  return 1
}

# Sleep until quota is expected back. Returns 1 when the wait budget is spent.
wait_for_quota() {
  local text="$1" target now secs until
  now=$(date '+%s')

  if target=$(extract_reset_epoch "$text"); then
    secs=$(( target - now + 60 ))          # +60s margin: resets are not to-the-second
    (( secs < 60 )) && secs=60
    until=$(date -r "$target" '+%H:%M' 2>/dev/null || date -d "@$target" '+%H:%M' 2>/dev/null || echo '?')
  fi

  # Sanity guard: no quota window is longer than a few hours. A parse that says
  # otherwise picked up an unrelated clock token — distrust it and wait blind.
  # Cheap to be wrong this way (retry in 30min); expensive the other way (sleep 20h).
  if [[ -n "${secs:-}" ]] && (( secs > ${LOOP_SANE_WAIT_H:-6} * 3600 )); then
    say "⚠️  Parsed a reset ${secs}s away — implausible, ignoring it and waiting blind."
    secs=''
  fi

  if [[ -z "${secs:-}" ]]; then
    secs=$BLIND_WAIT_SECONDS
    until="~$(( secs / 60 ))min"
    say "⚠️  Limit hit but no reset time could be parsed — falling back to a blind wait. Raw tail:"
    printf '%s\n' "$text" | tail -5 | tee -a "$LOG"
  fi

  if (( waited_total + secs > MAX_WAIT_SECONDS )); then
    say "🛑 Wait budget exhausted (${LOOP_MAX_WAIT_H:-24}h total). Stopping."
    notify "🛑 Loop $NAME fermo: budget di attesa esaurito. Va ripreso a mano."
    return 1
  fi

  waited_total=$(( waited_total + secs ))
  say "⏸  Usage limit reached. Sleeping ${secs}s, resuming around ${until}."
  notify "⏸ Loop $NAME in pausa: quota esaurita, riprende verso le ${until}."
  sleep "$secs"
  say "▶️  Resuming after quota wait."
  notify "▶️ Loop $NAME ripreso."
  return 0
}

# One Claude pass. Sets RUN_OUT and RUN_RC.
run_claude() {
  local tmp; tmp=$(mktemp)
  set +e
  claude -p --dangerously-skip-permissions --verbose < "$LOOP_DIR/$PROMPT" 2>&1 | tee -a "$LOG" "$tmp"
  RUN_RC=${PIPESTATUS[0]}
  set -e
  RUN_OUT=$(cat "$tmp"); rm -f "$tmp"
}

plan_is_done() {  # accepts both English and Italian plan headers
  grep -qE '^##?[[:space:]]*(Stato|Status):[[:space:]]*DONE' "$LOOP_DIR/IMPLEMENTATION_PLAN.md" 2>/dev/null
}

# ── Planning: a single pass, still quota-aware ────────────────────────────────

if [[ "$MODE" == "plan" ]]; then
  say "── PLANNING ───────────────────────────────"
  while :; do
    run_claude
    if (( RUN_RC != 0 )) && is_limit_error "$RUN_OUT"; then
      wait_for_quota "$RUN_OUT" || exit 1
      continue
    fi
    break
  done
  say "Planning done. Review IMPLEMENTATION_PLAN.md, then run: ./loop.sh build"
  exit 0
fi

# ── Building: loop until the plan signals completion or MAX is hit ────────────

say "── BUILD start (max $MAX iterations) ──────"
i=0
while (( i < MAX )); do
  run_claude

  # A quota failure is NOT an iteration: wait it out, then retry the same task.
  if (( RUN_RC != 0 )) && is_limit_error "$RUN_OUT"; then
    wait_for_quota "$RUN_OUT" || exit 1
    continue
  fi

  i=$((i+1))
  say "── BUILD iteration $i/$MAX done (exit $RUN_RC) ──"

  if plan_is_done; then
    say "✅ Plan marked DONE after $i iteration(s). Exiting."
    notify "✅ Loop $NAME completato in $i iterazioni."
    exit 0
  fi

  # Non-quota failure: surface it, keep going — a fresh context may recover.
  if (( RUN_RC != 0 )); then
    say "⚠️  Iteration exited $RUN_RC (not a quota error). Continuing."
  fi
done

say "⚠️  Reached max iterations ($MAX) without DONE. Review the plan and re-run if needed."
notify "⚠️ Loop $NAME: raggiunte $MAX iterazioni senza DONE. Serve una tua occhiata."
