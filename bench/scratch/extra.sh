#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile="${1:-scratch}"
. bench/scratch/profile.sh
tmp=$(mktemp -d "$out"/large.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
exe="$out"/arena
before=$(shasum -a 256 "$exe" | cut -d' ' -f1)
for name in perf/grind-ring-5 perf/unit-like-eta-fail reachability init std con-leche cedar navier-stokes-euler cslib mathlib; do
    file=good/$name.ndjson
    digest=$(jq -er --arg file "$file" '.base.extras[] |select(.file==$file)|.sha256' bench/arena/replay-merged.json)
    sh bench/arena/replay-input.sh "$name" "$tmp" >&2
    printf '%s  %s\n' "$digest" "$tmp/$file" | shasum -a 256 -c -s
    "$exe" "$tmp/$file"
    unlink "$tmp/$file"
    printf '%s\n' "$file" >&2
done
test "$before" = "$(shasum -a 256 "$exe" | cut -d' ' -f1)"
printf '{"binary":"%s","accepted":10,"mathlib":true}\n' "$before"
