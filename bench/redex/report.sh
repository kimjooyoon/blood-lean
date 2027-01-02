#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=${2:-redex}
case "$profile" in redex) base=admission ;; fold) base=redex ;; *) exit 2 ;; esac
out=.build/$profile
d=bench/$profile
tmp=$(mktemp -d "$out/report.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/measure" kernel pool "$d/kernel.json" "$d/repeat.json" total > "$tmp/wtn"
"$out/measure" table "$d/ci.json" root > "$tmp/table"
"$out/measure" table "$d/ci.json" context > "$tmp/cost"
"$out/measure" table "$d/ci.json" regressions > "$tmp/regressions"
jq -sce --arg ref "$base" --arg profile "$profile" --arg key "${1:-all}" --rawfile rows "$tmp/table" --argjson bytes "$(wc -c < "$tmp/regressions")" \
   -f bench/redex/report.jq "$tmp/wtn" "$d/kernel.json" "$d/repeat.json" "$d/ci.json" "$tmp/cost" \
   "$d/checks.json" "$d/stream.json" bench/standings.json "bench/$base/checks.json" "bench/$base/kernel.json" bench/semantics.json
