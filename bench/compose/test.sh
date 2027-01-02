#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case ${2:-compose} in
    compose|prefilter|fields|reserve|congruent|frontier|bounded) out=.build/${2:-compose} ;;
    *) exit 2 ;;
esac
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/compose/ComposeTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==58 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.composed==9 and .restored==.composed and .forced==.replayed and .fired==.compared and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/compose/ComposeTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/ComposeTest.olean" "$tmp/ComposeTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export ComposeTest ComposeTest.{swapped,selected,nonzero,repeated,pred,extra,after,guarded,fallback,generic} | cmp - "$tmp/packet"
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" ComposeTest 58 10 <<'CASES'
swapped original 0
swapped selected 1
selected nonzero 0
swapped nonzero 1
nonzero repeated 1
repeated pred 1
pred extra 1
extra after 1
repeated guarded 0
guarded fallback 1
after generic 1
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:10,steps:($report[0].shadow|del(.grouped,.paths,.path_steps,.path_replays)),
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
