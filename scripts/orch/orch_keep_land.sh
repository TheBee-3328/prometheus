#!/usr/bin/env bash
# orch_keep_land.sh — post-KEEP ritual: docs tip already on main → ALWAYS push origin.
# Usage: orch_keep_land.sh <SCORE> [agent-branch] [one-line-note]
set -euo pipefail

SCORE="${1:?SCORE required}"
BRANCH="${2:-}"
NOTE="${3:-KEEP landed}"

ROOT="${PROMETHEUS_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
ORCH_DIR="${PROMETHEUS_ORCH_DIR:-$(cd "$(dirname "$0")" && pwd)}"
cd "$ROOT"

echo "orch_keep_land: SCORE=${SCORE} branch=${BRANCH:-none} note=${NOTE}"

if git log -1 --format=%B | grep -qi 'co-authored-by:.*cursor'; then
  echo "orch_keep_land: WARN tip commit still has Cursor coauthor — fix before next KEEP" >&2
fi

"$ORCH_DIR/orch_push_main.sh" "KEEP SCORE=${SCORE} ${NOTE}" "${BRANCH}"

if [[ -x "${HOME}/.prometheus/discord_notify.js" ]]; then
  "${HOME}/.prometheus/discord_notify.js" keep \
    --title "KEEP · main pushed" \
    --desc "${NOTE}" \
    --field "SCORE|${SCORE}|true" \
    --field "commit|$(git rev-parse --short HEAD)|true" \
    --field "origin|pushed|true" || true
elif [[ -x /tmp/agent-home/.prometheus/discord_notify.js ]]; then
  /tmp/agent-home/.prometheus/discord_notify.js keep \
    --title "KEEP · main pushed" \
    --desc "${NOTE}" \
    --field "SCORE|${SCORE}|true" \
    --field "commit|$(git rev-parse --short HEAD)|true" \
    --field "origin|pushed|true" || true
fi

echo "orch_keep_land: done"
