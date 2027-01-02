#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
exe=.build/pipe/arena
archive=.build/arena-library/good/mathlib.ndjson.zst
tmp=$(mktemp -d .build/pipe/preload.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
digest() { shasum -a 256 "$1" | cut -d' ' -f1; }
key=$(digest "$exe")
export_sha=$(jq -er .sha256 bench/fold/mathlib.json)
test "$(bash bench/fold/mathlib.sh digest)" = "$export_sha"
zstd -qdc "$archive" | (
    for _ in {1..100}; do
        size=$(stat -Lf %z /dev/stdin)
        if test "$size" -gt 0; then break; fi
        sleep 0.01
    done
    test "$size" -gt 0
    echo "$size" > "$tmp/queued"
    /usr/bin/time -l "$exe" /dev/stdin 2>"$tmp/time"
)
test "$(digest "$exe")" = "$key"
jq -nce --arg arena "$key" --arg sha "$export_sha" --argjson queued "$(cat "$tmp/queued")" \
    --argjson rss "$(awk '/maximum resident set size/{print $1}' "$tmp/time")" \
    --argjson work "$(awk '/instructions retired/{print $1}' "$tmp/time")" '
    if $rss>0 and $work>0 and $queued>0 then
      {official:false,arena:$arena,sha256:$sha,queued_bytes:$queued,exit:0,peak_bytes:$rss,instructions:$work}
    else error("pipe") end'
