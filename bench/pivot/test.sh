#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-pivot}
case "$profile" in pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/pivot/PivotTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==43 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.planned==18 and .planned==.checked and .forced==.replayed and .fired==.compared and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/pivot/PivotTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/PivotTest.olean" "$tmp/PivotTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export PivotTest PivotTest.{found,middle,lost,first,fresh,reverse,beyond,empty} | cmp - "$tmp/packet"
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" PivotTest 43 8 <<'CASES'
original original 0
found middle 1
found lost 1
found first 1
middle first 1
lost first 1
fresh reverse 1
reverse beyond 1
beyond empty 0
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:8,steps:($report[0].shadow|del(.grouped,.paths,.path_steps,.path_replays,.composed,.restored,.segments,.skipped_steps,.replayed_steps,.reused,.exact)),
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
