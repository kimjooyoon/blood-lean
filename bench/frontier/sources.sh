#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-frontier}
case "$profile" in frontier|bounded) ;; *) exit 2 ;; esac
. bench/redex/pins.sh
p=$d
tmp=$(mktemp -d "$out/coverage.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
raw=.build/round/pr-$run.json
if [[ -s $raw ]]; then
    "$tool" pr-sources "$second" "$raw" | cmp - "$p/sources.json"
    jq -es --slurpfile raw "$raw" '
        . as [$s,$l] |
        ($l.cases|INDEX(.name)) as $cases |
        [$raw[0].results[]|select($cases[.test]!=null)] as $r |
        ($r|group_by(.test)|all((map(.test_hash)|unique|length)==1)) and
        ([$r|group_by(.checker)[] |
            {checker:.[0].checker,same:map(select(.github_run_id==$s.run))|length,
             other:map(select(.github_run_id!=$s.run))|length}]==($s.rows|map(del(.complete))))' \
        "$p/sources.json" "$p/linux.json" >/dev/null
fi
jq -sce --rawfile table "$p/peers.tsv" --rawfile history "$p/history.tsv" --rawfile cpu "$p/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$p"/{linux,labels,target,peak,rates}.json > "$tmp/peers"
jq -sce -f bench/frontier/arena.jq "$tmp/peers" "$p"/{sources,gap,job}.json > "$tmp/arena"
for change in '.cases+=1' '.rows[1].same+=1' '.complete+=1' '.fresh_complete+=1' \
    '.rows[1].checker=.rows[0].checker' '.rows[0].complete|=not' '.mathlib=true'; do
    jq -c "$change" "$p/sources.json" > "$tmp/bad"
    if jq -sce -f bench/frontier/arena.jq "$tmp/peers" "$tmp/bad" "$p"/{gap,job}.json > "$tmp/wrong" 2>&1; then exit 1; fi
    grep -q run_coverage "$tmp/wrong"
done
"$tool" pr-bins "$first" "$second" "$d/linux.json" | cmp - "$d/bins.json"
jq -es '
    def bin: ./1000000 | if .>=15 and .<19 then 0 elif .>=31 and .<35 then 1 elif .>=63 and .<67 then 2 else 3 end;
    . as [$b,$k,$l] |
    ($l.cases|map(select(.after*100>=.before*99 and .after*100<=.before*101)|[(.old_ns|bin),(.new_ns|bin)])) as $points |
    $b.runs==$l.runs and $b.count==$k.within.count and $b.wall_ns==$k.within.wall_ns and
    $b.counts==[range(4) as $i|[range(4) as $j|[$points[]|select(.==[$i,$j])]|length]] and
    ($b.counts|flatten|add)==$b.count and $b.causal==false and $b.corrected==false' \
    "$p"/{bins,bands,linux}.json >/dev/null
