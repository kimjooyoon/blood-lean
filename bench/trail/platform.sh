#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-trail}
. bench/redex/pins.sh
tmp=$(mktemp -d "$out/platform.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
compare() { "$tool" pr-platform "$first" "$second" "$d/linux.json" "$d/ci.json" "$1"; }
compare "$d/second.json" > "$tmp/report"
jq -e '.matched==51 and .mathlib==false and
    (.improved_work|length)==.instructions.improved and
    (.regressed_work|length)==.instructions.regressed and
    all((.wall_ns,.instructions,.peak_rss); .improved+.regressed+.mixed_or_within==51)' "$tmp/report" >/dev/null
for mutation in '.cases[0].sha256="bad"' '.cases[1]=.cases[0]' '.cases[0].before.instructions[1]=0' \
    '.cases[0].after.exit[0]=2' '.cases[0].expected=2' '.patch="bad"' '.cases|=reverse'; do
    jq -c "$mutation" "$d/second.json" > "$tmp/wrong"
    if compare "$tmp/wrong" > "$tmp/reply" 2>&1; then exit 1; fi
    grep -q platform_ "$tmp/reply"
done
jq . "$d/ci.json" > "$tmp/copy"
if compare "$tmp/copy" > "$tmp/reply" 2>&1; then exit 1; fi
grep -q platform_duplicate "$tmp/reply"
cat "$tmp/report"
