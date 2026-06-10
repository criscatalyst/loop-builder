#!/usr/bin/env bash
# loop.sh — the portable Ralph-style engine for /loop-builder.
# Feeds PROMPT_<mode>.md to the Claude CLI in a fresh context each iteration,
# until IMPLEMENTATION_PLAN.md is marked done or max-iterations is reached.
#
# Usage:
#   ./loop.sh plan            # run PLANNING once, then exit
#   ./loop.sh build           # run BUILDING loop (default), 15 iterations max
#   ./loop.sh build 30        # BUILDING loop, 30 iterations max
#
# Requires: the `claude` CLI on PATH, and a git-tracked directory (checkpoints).
set -euo pipefail

LOOP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-build}"            # plan | build
MAX="${2:-15}"               # max iterations (safety net)
PROMPT="PROMPT_${MODE}.md"

if [[ ! -f "$LOOP_DIR/$PROMPT" ]]; then
  echo "Missing $PROMPT in $LOOP_DIR" >&2; exit 1
fi
command -v claude >/dev/null || { echo "claude CLI not found on PATH" >&2; exit 1; }

# Planning is a single pass.
if [[ "$MODE" == "plan" ]]; then
  echo "── PLANNING ───────────────────────────────"
  claude -p --dangerously-skip-permissions --verbose < "$LOOP_DIR/$PROMPT"
  echo "Planning done. Review loops/$(basename "$LOOP_DIR")/IMPLEMENTATION_PLAN.md, then run: ./loop.sh build"
  exit 0
fi

# Building loops until the plan signals completion or MAX is hit.
i=0
while (( i < MAX )); do
  i=$((i+1))
  echo "── BUILD iteration $i/$MAX ────────────────"
  claude -p --dangerously-skip-permissions --verbose < "$LOOP_DIR/$PROMPT"

  if grep -qE '^##?\s*Status:\s*DONE' "$LOOP_DIR/IMPLEMENTATION_PLAN.md" 2>/dev/null; then
    echo "✅ Plan marked DONE after $i iteration(s). Exiting."
    exit 0
  fi
done

echo "⚠️  Reached max iterations ($MAX) without DONE. Review the plan and re-run if needed."
