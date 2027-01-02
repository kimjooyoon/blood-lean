#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case ${1:-} in ""|--fetch|--record) ;; *) exit 2 ;; esac
profile=${2:-relay}
case "$profile" in relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
. bench/redex/pins.sh
old=$("$tool" pr-run "$first")
test "$("$tool" pr-run "$second")" = "$run"
tmp=$(mktemp -d "$out/results.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
a=.build/round/pr-$old.json
b=.build/round/pr-$run.json
if [[ ${1:-} == --fetch ]]; then
    FROM_PR=$first PR=$second sh bench/round/ci.sh round-pr > "$tmp/linux.json"
else
    "$tool" pr "$first" "$second" "$a" "$b" > "$tmp/linux.json"
fi
"$tool" pr-labels "$first" "$second" "$a" "$b" > "$tmp/labels.json"
"$tool" pr-bands "$first" "$second" "$a" "$b" > "$tmp/bands.json"
"$tool" pr-rates "$first" "$second" "$a" "$b" > "$tmp/rates.json"
"$tool" pr-cpu "$first" "$second" "$a" "$b" > "$tmp/linux-cpu.tsv"
"$tool" pr-peers "$second" "$b" > "$tmp/peers.tsv"
"$tool" pr-target "$second" "$b" > "$tmp/target.json"
"$tool" pr-peak "$second" "$b" > "$tmp/peak.json"
"$tool" pr-table "$first" "$second" "$tmp/linux.json" "" > "$tmp/linux.tsv"
"$tool" pr-history "$tmp/linux.json" "$second" > "$tmp/history.tsv"
jq -sce --rawfile table "$tmp/peers.tsv" --rawfile history "$tmp/history.tsv" --rawfile cpu "$tmp/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$tmp"/{linux,labels,target,peak,rates}.json > "$tmp/index"
for name in bands.json linux.json labels.json rates.json linux-cpu.tsv peers.tsv target.json peak.json linux.tsv history.tsv; do
    if [[ ${1:-} == --record ]]; then
        if test -e "$d/$name"; then cmp "$tmp/$name" "$d/$name"; else mv "$tmp/$name" "$d/$name"; fi
    else
        cmp "$tmp/$name" "$d/$name"
    fi
done
jq -c 'map(select(.id=="nested-target" or .id=="nested-linux")|.body)' "$tmp/index"
