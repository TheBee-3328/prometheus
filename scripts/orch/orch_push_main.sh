#!/usr/bin/env bash
# orch_push_main.sh — push local main (and optional KEEP branch) to origin after improvement.
set -euo pipefail

ROOT="${PROMETHEUS_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
cd "$ROOT"

REASON="${1:-improvement}"
BRANCH_EXTRA="${2:-}"

AHEAD="$(git rev-list --count origin/main..main 2>/dev/null || echo 0)"
if [[ "${AHEAD}" -eq 0 ]]; then
  echo "orch_push_main: main already synced with origin (ahead=0) reason=${REASON}"
  exit 0
fi

echo "orch_push_main: pushing main (${AHEAD} commits ahead) reason=${REASON}"
git push origin main
echo "orch_push_main: main → origin/main OK @ $(git rev-parse --short HEAD)"

if [[ -n "${BRANCH_EXTRA}" ]]; then
  if git show-ref --verify --quiet "refs/heads/${BRANCH_EXTRA}"; then
    echo "orch_push_main: also pushing ${BRANCH_EXTRA}"
    git push -u origin "${BRANCH_EXTRA}" || echo "orch_push_main: WARN branch push failed ${BRANCH_EXTRA}"
  fi
fi

echo "$(date -u +%Y-%m-%dT%H:%MZ) PUSH_MAIN ahead=${AHEAD} reason=${REASON} head=$(git rev-parse --short HEAD)" \
  >> "${HOME}/.prometheus/orch_monitor.log" 2>/dev/null || true
