#!/usr/bin/env bash
set -euo pipefail
SCORE="${1:?SCORE required}"
BRANCH="${2:-}"
NOTE="${3:-KEEP landed}"
ROOT="${PROMETHEUS_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
ORCH_DIR="${PROMETHEUS_ORCH_DIR:-$(cd "$(dirname "$0")" && pwd)}"
cd "$ROOT"
echo "orch_keep_land: SCORE=${SCORE} branch=${BRANCH:-none} note=${NOTE}"
if git log -1 --format=%B | grep -qi 'co-authored-by:.*cursor'; then
  echo "orch_keep_land: WARN tip commit still has Cursor coauthor" >&2
fi
"$ORCH_DIR/orch_push_main.sh" "KEEP SCORE=${SCORE} ${NOTE}" "${BRANCH}"
NOTIFY="$ORCH_DIR/discord_notify.js"
if [[ -x "$NOTIFY" ]]; then
  node "$NOTIFY" keep \
    --title "KEEP · main pushed" \
    --desc "${NOTE}" \
    --field "SCORE|${SCORE}|true" \
    --field "commit|$(git rev-parse --short HEAD)|true" \
    --field "origin|pushed|true" || true
fi
echo "orch_keep_land: done"
