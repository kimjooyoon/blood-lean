#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/quotient
out=.build/quotient
tmp=$(mktemp -d "$out/report.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/measure" kernel pool "$dir/kernel.json" "$dir/repeat.json" total > "$tmp/pooled"
"$out/measure" kernel "$dir/recheck.json" total > "$tmp/recheck"
"$out/measure" table "$dir/recheck-ci.json" total > "$tmp/recheck-ci"
"$out/measure" table "$dir/ci.json" context > "$tmp/ci"
"$out/measure" table "$dir/extras.json" context > "$tmp/extras"
for name in ci extras; do
    "$out/measure" table "$dir/$name.json" regressions > "$tmp/$name-regressions"
done
jq -sce --arg key "${1:-all}" --argjson ci_bytes "$(wc -c < "$tmp/ci-regressions")" \
    --argjson extras_bytes "$(wc -c < "$tmp/extras-regressions")" -f "$dir/report.jq" "$tmp/pooled" "$dir/kernel.json" "$dir/repeat.json" \
    "$dir/checks.json" bench/admission/checks.json bench/admission/kernel.json bench/semantics.json \
    "$dir/ci.json" "$dir/extras.json" "$tmp/ci" "$tmp/extras" \
    "$dir/work.json" bench/admission/history.json "$tmp/recheck" "$dir/recheck.json" "$dir/recheck-ci.json" "$dir/rebuilt.json"
