#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/congruent
src=bench/congruent
tmp=$(mktemp -d "$out/cost.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for file in .build/wtn/{Chain,Budget}.ndjson .build/arena-2027-01-01/good/perf/magma-list-pair-n21.ndjson; do
    key=${file##*/}
    sha=$(shasum -a 256 "$file"|cut -d' ' -f1)
    "$out/counters" "$file" > "$tmp/meter"
    "$out/counters" "$file" | cmp - "$tmp/meter"
    "$out/weights" "$file" > "$tmp/raw"
    test "$sha" = "$(shasum -a 256 "$file"|cut -d' ' -f1)"
    jq -sce --arg key "${key%.ndjson}" --arg sha "$sha" --slurpfile inputs "$src/weights.json" '
        . as [$a,$b] |
        ($inputs[0].rows|map(select(.name==$key and .sha256==$sha))|first) as $row |
        if ($a|del(.counters,.top[].counters))!=$b or $b.declarations!=$row.n or
           $b.ticks!=$row.ticks[1] or $b.nodes!=$row.nodes[1] or $b.fallback!=0 or
           ([$a,$a.top[]]|any(.counters[0]>.ticks or .counters[1]<.counters[2] or .counters[2]<.counters[3] or
              (.counters|length)!=14)) or
           any(range(14); . as $i| ([$a.top[].counters[$i]]|add)>$a.counters[$i])
        then error("counter_scope") else $a+{name:$key,sha256:$sha} end' "$tmp/meter" "$tmp/raw" >> "$tmp/rows"
done
jq -sce '{
    scope:"in-order declarations",timing:false,repeats:2,
    first:"Hc.step_on within outermost Hc.compare_new",
    rest:"method calls",
    columns:["ticks_in_compare","compare","compare_new","eq_core","eq_binder","eval","eval_app","eval_binder","whnf","unfold","infer","check","check_arg","small_spine"],
    wtn:{decls:(.[0:2]|map(.declarations)|add),ticks:(.[0:2]|map(.ticks)|add),comparison:(.[0:2]|map(.counters[0])|add)},
    rows:.}' "$tmp/rows"
