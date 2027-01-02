#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case ${2:-congruent} in congruent|frontier|bounded) out=.build/${2:-congruent} ;; *) exit 2 ;; esac
mode=${1:-full}
case "$mode" in smoke|full) ;; *) exit 2 ;; esac
tmp=$(mktemp -d "$out/fixture.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/congruent/CongruentTest.ndjson.gz > "$tmp/packet"
if [[ $mode == full ]]; then
    cp bench/congruent/CongruentTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/CongruentTest.olean" "$tmp/CongruentTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export CongruentTest CongruentTest.{sameTrue,sameFalse,otherData,otherHead,otherType,timeout,captured} | cmp - "$tmp/packet"
    "$out/replay" "$tmp/packet" > "$tmp/audit"
    jq -e '.checked==61 and .fallback==0 and .hits==2 and .compared==5 and .exhausted==1 and
        .positive==1 and .negative==1 and .distinct_types==2 and .distinct_terms==2 and
        .hits==.replayed and .rejected==false' "$tmp/audit" >/dev/null
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" CongruentTest 61 7 <<'PAIRS'
sameTrue original 0
sameTrue sameFalse 0
sameTrue otherData 1
sameFalse otherData 1
sameTrue otherHead 1
sameFalse otherHead 1
otherData otherHead 0
sameTrue otherType 0
sameFalse otherType 0
otherData otherType 1
otherHead otherType 1
sameTrue timeout 1
sameFalse timeout 1
otherData timeout 0
otherHead timeout 0
otherType timeout 1
sameTrue captured 1
sameFalse captured 1
otherData captured 1
otherHead captured 1
otherType captured 1
timeout captured 1
PAIRS
jq -Rnc '{roots:7,cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows" > "$tmp/cases"
if [[ $mode == full ]]; then
    jq -sce '.[0]+{audit:.[1]}' "$tmp/cases" "$tmp/audit"
else
    cat "$tmp/cases"
fi
