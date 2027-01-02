#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-fields}
case "$profile" in fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
. bench/redex/pins.sh
raw=.build/round/pr-$run.json
tmp=$(mktemp -d "$out/gap.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
if [[ ${1:-} == --record || -f $raw ]]; then
    "$tool" pr-gap "$second" "$raw" > "$tmp/report"
    verify_gap() {
        jq -es --slurpfile raw "$raw" -f bench/fields/gap.jq "$d"/{target,linux}.json "$1" >/dev/null
    }
    verify_gap "$tmp/report"
    for change in '.same_run+=1' '.peer_runs=[]' '.wall_ns|=reverse' '.total_gap_ns+=1' '.order|=reverse' '.top+=[{}]'; do
        jq -c "$change" "$tmp/report" > "$tmp/mutation"
        if verify_gap "$tmp/mutation" 2>/dev/null; then exit 1; fi
    done
    if [[ ${1:-} == --record && ! -e $d/gap.json ]]; then cp "$tmp/report" "$d/gap.json"; fi
    cmp "$tmp/report" "$d/gap.json"
fi
jq -es '. as [$t,$g] |
    $g.run==$t.run and $g.mathlib==false and $g.published_rank==false and
    $g.order==["blood-lean",$t.wall_ns.peer] and $g.position==$t.wall_ns.position and
    $g.wall_ns==[$t.wall_ns.total,$t.wall_ns.best] and $g.matched==$t.cases and
    $g.must_save_ns==$t.wall_ns.must_save and $g.same_run<=$g.matched and
    $g.wins+$g.ties<=$g.matched and ($g.peer_runs|length)>0 and
    all($g.top[];.gap_ns>0 and .gap_ns==.wall_ns[0]-.wall_ns[1])' "$d"/{target,gap}.json >/dev/null
cat "$d/gap.json"
