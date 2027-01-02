#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/frontier
mkdir -p .build/frontier
tmp=$(mktemp -d .build/frontier/bounds.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
tool=.build/round/compare
"$tool" work-bounds "$src/clocks.json" > "$tmp/actual"
for change in 'reverse' '.[0].sha256="bad"' '.[0].probes|=.[1:]' '.[0].probes[0]|=.[1:]' \
    '.[0].probes[0][0][0]+=1' '.[0].probes[1][0][2]=60000000001' '.[0].probes[0][1][6]=60000000001' \
    '.[1].probes[0][0]|=.+[0]' '.[0].probes[1][1][2]=.[0].probes[1][1][1]|.[0].probes[1][1][6]=0'; do
    jq -c "$change" "$src/clocks.json" > "$tmp/wrong"
    if "$tool" work-bounds "$tmp/wrong" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q '^bounds_' "$tmp/err"
done
jq -ce --slurpfile clocks "$src/clocks.json" --slurpfile w "$src/wtn.json" '
    def median: sort|.[3];
    def bound(full;part): [((map(full)|add)/8|ceil),(map(part)|max)]|max;
    ($clocks[0]|map({module,decls:(.probes[0]|map(.[0])|add),
        total_ns:(.probes|map(bound(.[1];.[5]))),
        after_free_compare_ns:(.probes|map(bound(.[1]-.[2];.[5]-.[6])))})) as $expected |
    if .!=$expected or $w[0].goal_x!=10000 or $w[0].max_ns!=($w[0].lean_ns/10000|floor)
    then error("bounds_oracle") else
    {model:"bench/frontier/Bounds.lean",assumptions:["fixed observed worker intervals","indivisible declarations",
      "8 lanes","comparison costs zero in residual","sum of per-module medians"],instrumented:true,
      speed_measurement:false,roots:false,budget_ns:$w[0].max_ns,
      floor_ns:(map(.total_ns|median)|add),residual_floor_ns:(map(.after_free_compare_ns|median)|add),rows:.}
    end' "$tmp/actual"
