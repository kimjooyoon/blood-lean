#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/witness
out=.build/witness
tmp=$(mktemp -d "$out/phases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
archive=.build/arena-library/good/mathlib.ndjson.zst
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
binary=$(sha "$out/stages")
digest=$(sha "$archive")
test "$digest" = "$(jq -er '.archive' "$src/mathlib.json")"
mkfifo "$tmp/input"
for mode in read full full read; do
    zstd -qdc "$archive" > "$tmp/input" &
    producer=$!
    rc=0
    /usr/bin/time -l "$out/stages" "$mode" "$tmp/input" < /dev/null > "$tmp/sample" 2> "$tmp/counters" || rc=$?
    wait "$producer"
    test "$rc" = 0 || { cat "$tmp/counters" >&2; exit 1; }
    jq -ec --arg mode "$mode" --argjson instructions "$(awk '/instructions retired/{print $1}' "$tmp/counters")" \
        --argjson rss "$(awk '/maximum resident set size/{print $1}' "$tmp/counters")" \
        '.+{mode:$mode,instructions:$instructions,rss:$rss}' "$tmp/sample" >> "$tmp/samples"
done
test "$binary" = "$(sha "$out/stages")"
test "$digest" = "$(sha "$archive")"
jq -sce --arg binary "$binary" --arg digest "$digest" \
    '{binary:$binary,archive:$digest,official:false,pgo:false,stream:true,samples:.}' "$tmp/samples"
