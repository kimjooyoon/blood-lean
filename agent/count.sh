#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dir=.build/agent
tmp=$(mktemp -d "$dir/counters.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
case "$1" in
    golden) gzip -dc bench/round/Golden.ndjson.gz > "$tmp/input"; file="$tmp/input" ;;
    Chain|Budget) file=".build/wtn/$1.ndjson" ;;
    mathlib) sh bench/arena/replay-input.sh mathlib "$tmp"; file="$tmp/good/mathlib.ndjson" ;;
    *) exit 2 ;;
esac
jq -ce --arg k "$1" '.[]|select(.module==$k)' agent/counts.json > "$tmp/pin"
digest=$(jq -er .export_sha256 "$tmp/pin")
printf '%s  %s\n' "$digest" "$file" | shasum -a 256 -c -s
"$dir/counts" "$file" > "$tmp/measured"
jq -ce 'del(.module,.export_sha256)' "$tmp/pin" | cmp - "$tmp/measured"
jq -ce '{module,decls,matched:.pass[2].equal}' "$tmp/pin"
