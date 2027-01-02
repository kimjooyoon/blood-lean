#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-relay}
case "$profile" in relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
. bench/redex/pins.sh
src=$d
old=$("$tool" pr-run "$first")
before=.build/round/pr-$old.json
after=.build/round/pr-$run.json
if test -s "$before" && test -s "$out/results-$run.zip"; then bash bench/relay/job.sh "" "$profile" >/dev/null;fi
if test -s "$before" && test -s "$after"; then bash bench/relay/collect.sh "" "$profile" >/dev/null;fi
jq -es '
    def stats:
        {count:length,wall_ns:[(map(.old_ns)|add//0),(map(.new_ns)|add//0)],
         cpu_ns:[(map(.cpu_ns[0])|add//0),(map(.cpu_ns[1])|add//0)],
         instructions:[(map(.before)|add//0),(map(.after)|add//0)],
         rss_max:[(map(.old_rss)|max//0),(map(.new_rss)|max//0)]};
    . as [$bands,$pair,$times,$early,$labels] |
    ($times.rows | INDEX(.name)) as $index |
    ($pair.cases | map(.+{cpu_ns:$index[.name].cpu_ns})) as $rows |
    ($rows|stats) as $all |
    $bands.runs==$pair.runs and $times.runs==$pair.runs and $early.runs==$pair.runs and
    $bands.instruction_pct==1 and $bands.causal==false and $labels.identical==$early.labeled and
    $labels.accepted==$early.accepted and $labels.rejected==$early.rejected and
    $all.count==$early.before.n and $all.count==$early.after.n and $all.count==$pair.matched and
    $all.wall_ns==[$early.before.ns,$early.after.ns] and
    $all.cpu_ns==[$early.before.cpu_ns,$early.after.cpu_ns] and
    $all.instructions==[$early.before.instructions,$early.after.instructions] and
    $all.rss_max==[$early.before.peak,$early.after.peak] and
    $bands.lower==($rows|map(select(.after*100<.before*99))|stats) and
    $bands.higher==($rows|map(select(.after*100>.before*101))|stats) and
    $bands.within==($rows|map(select(.after*100>=.before*99 and .after*100<=.before*101))|stats)' \
    "$src"/{bands,linux,rates,job,labels}.json >/dev/null
