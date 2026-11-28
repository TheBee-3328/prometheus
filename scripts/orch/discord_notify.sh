#!/usr/bin/env bash
# Usage: discord_notify.sh "title" "description" [color_decimal]
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
WH=$(tr -d '[:space:]' < "$DIR/discord_webhook.url")
TITLE=${1:-PROMETHEUS}
DESC=${2:-}
COLOR=${3:-3447003}
BODY=$(TITLE="$TITLE" DESC="$DESC" COLOR="$COLOR" node -e '
const title=(process.env.TITLE||"").slice(0,256);
const desc=(process.env.DESC||"").slice(0,3900);
const color=parseInt(process.env.COLOR||"3447003",10);
console.log(JSON.stringify({embeds:[{title, description:desc, color, timestamp:new Date().toISOString()}]}));
')
curl -sS -o /tmp/discord_last.http -w '%{http_code}' \
  -H 'Content-Type: application/json' -d "$BODY" "$WH"
echo
