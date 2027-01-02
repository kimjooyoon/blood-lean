#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/scatter
out=.build/scatter
tmp=$(mktemp -d "$out/replay.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for m in Chain Budget; do
    "$out/meter" ".build/wtn/$m.ndjson" > "$tmp/$m.json"
    cmp "$tmp/$m.json" "$p/$m.json"
    "$out/meter" ".build/wtn/$m.ndjson" | cmp - "$tmp/$m.json"
done
report() { jq -sce -f "$p/report.jq" bench/frontier/timing.json "$1" "$tmp/Budget.json"; }
report "$tmp/Chain.json" | cmp - "$p/report.json"
for change in '.sha256="bad"' '.variants[1].mode=0' '.variants|=.[1:]' '.variants[0].rows[1].start+=1' \
    '.variants[0].rows[1].resets=1' '.variants[0].rows[0].fallback=1' '.variants[0].rows[0].slots=4096' \
    '.variants[0].rows[0].suffix=100000' '.variants[0].rows[0].retypes=0.5' '.variants[0].rows[0].writes+=1' \
    '.variants[13].rows[0].retypes=-1' '.variants[13].rows[0].revalues=4000'; do
    jq -c "$change" "$tmp/Chain.json" > "$tmp/bad"
    if report "$tmp/bad" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -Eq 'scatter_(scope|selection)' "$tmp/err"
done
