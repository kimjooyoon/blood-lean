#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-relay}
case "$profile" in relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/relay/RelayTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==55 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.chains==6 and .identical==6 and .forwarded==11 and .forced==2 and .replayed==2 and .fired==.compared and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/relay/RelayTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/RelayTest.olean" "$tmp/RelayTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export RelayTest RelayTest.{dependentCase,keep,send,both,capture,ignore,le,gt,eq} | cmp - "$tmp/packet"
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" RelayTest 55 9 <<'CASES'
original original 0
keep send 1
keep capture 0
keep ignore 1
send both 1
send ignore 1
both capture 1
capture ignore 1
gt eq 1
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:9,steps:($report[0].shadow|del(.grouped,.paths,.path_steps,.path_replays,.composed,.restored,.segments,.skipped_steps,.replayed_steps,.reused,.exact,.planned,.checked)),
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
