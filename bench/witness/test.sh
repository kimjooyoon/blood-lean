#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-witness}
case "$profile" in witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/witness/WitnessTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==267 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.reused==4 and .reused==.exact and .forced==.replayed and .fired==.compared and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/witness/WitnessTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/WitnessTest.olean" "$tmp/WitnessTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export WitnessTest WitnessTest.{allTrue,changed,shifted,reversed,secondData,collision} | cmp - "$tmp/packet"
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" WitnessTest 267 56 <<'CASES'
original original 0
allTrue changed 1
allTrue shifted 1
allTrue reversed 1
allTrue secondData 1
allTrue collision 1
changed shifted 1
changed reversed 0
changed secondData 0
changed collision 0
shifted secondData 1
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:6,steps:($report[0].shadow|del(.grouped,.paths,.path_steps,.path_replays,.segments,.skipped_steps,.replayed_steps)),
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
