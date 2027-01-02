#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/admission
out=.build/admission
tmp=$(mktemp -d "$out/report.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/measure" kernel pool "$dir/kernel.json" "$dir/repeat.json" total > "$tmp/pooled"
"$out/compare" read "$dir/release.json" > "$tmp/mathlib"
jq -ce --arg key wtn --slurpfile plans bench/locality/plans.json -f "$dir/history.jq" "$dir/history.json" > "$tmp/history"
"$out/measure" table "$dir/ci.json" context > "$tmp/ci"
"$out/measure" table "$dir/extras.json" context > "$tmp/extras"
jq -sce --arg key "${1:-all}" -f "$dir/report.jq" "$tmp/pooled" "$tmp/mathlib" "$tmp/history" \
    "$dir/kernel.json" "$dir/repeat.json" "$dir/release.json" "$dir/checks.json" \
    bench/stream/kernel.json bench/stream/release.json bench/semantics.json "$dir/ci.json" "$dir/extras.json" \
    "$tmp/ci" "$tmp/extras"
