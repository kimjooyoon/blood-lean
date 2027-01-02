#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/retention
out=.build/retention
tmp=$(mktemp -d "$out/check.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/gold"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/gold" | shasum -a 256 -c -s
"$out/count" "$tmp/gold" | shasum -a 256 | cut -d' ' -f1 | cmp - "$src/golden.hash"
for i in 1 2; do "$out/count" --wtn | cmp - "$src/trace.json"; done
report() { jq -ce --slurpfile pin bench/frontier/timing.json -f "$src/report.jq" "$1"; }
report "$src/trace.json" | cmp - "$src/report.json"
for change in '.studies[0].sha256="bad"' '.studies[0].rows[0].keys=-1' '.studies[0].rows[0].values=5.5' \
              '.studies[1].rows[2].end+=1' '.studies[1].rows[0].slots+=1' '.studies[1].rows[10].fallback=1' \
              '.studies[0].rows[8].retypes+=1' '.allocation.scales[0]=4' '.allocation.price-=1' \
              '.allocation.penalties[1]+=1|.allocation.penalties[0]-=1' '.allocation.repeats-=1' '.replays=0'; do
    jq -c "$change" "$src/trace.json" > "$tmp/invalid"
    if report "$tmp/invalid" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -Eq 'capacity_(trace|certificate)' "$tmp/err"
done
"$out/lab-trial" smoke > "$tmp/smoke"
jq -e '.smoke=="ok"' "$tmp/smoke" >/dev/null
"$out/lab-trial" memo | cmp - agent/memo.json
"$out/lab-trial" schedule all | cmp - bench/scheduling.json
"$out/lab-trial" semantics all | cmp - bench/semantics.json
sh bench/scratch/check.sh retention | cmp - "$src/local.json"
