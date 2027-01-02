#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-reserve}
case "$profile" in reserve|congruent) parent=fields ;; frontier) parent=congruent ;; retention|bounded) parent=frontier ;; *) exit 2 ;; esac
out=.build/$profile
src=bench/$profile
work=$(mktemp -d "$out/run.XXXXXXXX")
trap 'rm -r "$work"' EXIT
if [[ ${1:-verify} == run ]]; then
    for key in perf/grind-ring-5 perf/unit-like-eta-fail; do
        sh bench/arena/replay-input.sh "$key" "$work" >&2
    done
    for pass in ci second; do
        "$out/measure" run ci "$work" > "$work/$pass.json"
        "$out/measure" table "$work/$pass.json" all > "$work/$pass.tsv"
        cp "$work/$pass.json" "$work/$pass.tsv" "$out/"
    done
    src=$out
else
    [[ ${1:-verify} == verify ]]
    for pass in ci second; do
        "$out/measure" table "$src/$pass.json" all | cmp - "$src/$pass.tsv"
    done
fi
jq -sce --arg trial "$profile" --arg parent "$parent" --slurpfile ref "bench/$parent/ci.json" '
    def rows: split("\n")[1:-1]|map(split("\t"));
    def report:
      . as $c | ([$c[].control]|unique) as $old | ([$c[].candidate]|unique) as $new |
      if ($old|length)!=1 or ($new|length)!=1 or $old[0]!=$ref[0].candidate or
         $old[0]==$new[0] or $c[0]==$c[1] or
         any($c[];.official or (.cases|map([.name,.sha256,.expected]))!=($ref[0].cases|map([.name,.sha256,.expected])))
      then error("comparison") else
      {order:[$parent,$trial],official:false,mathlib:false,matched:51,baseline:$old[0],candidate:$new[0]} end;
    def metrics($key):
        [$a,$b]|map(rows|map(select(.[0]==$key))|if length==1 then .[0] else error("row") end) |
        . as $rows | def pair($i): [$i,$i+1]|map(. as $j|$rows|map(.[$j]|tonumber)|add/length|round);
        {ns:pair(2),instructions:pair(5),peak:([8,9]|map(. as $j|[$rows[][$j]|tonumber]|max))} |
        . + {wall_x:(.ns[0]/.ns[1]),work_x:(.instructions[0]/.instructions[1])};
    report + {total:metrics("total"),rejected_input:metrics("perf/ite-taken-branch-bad"),
        accepted_input:metrics("perf/magma-list-pair-n21"),accepted:metrics("accepted"),rejected:metrics("rejected")} +
        (if $trial=="frontier" then {branch:metrics("perf/ite-taken-branch"),short:metrics("perf/short-circuit-and"),
         tree:metrics("perf/args-before-unfold-tree")} elif $trial=="bounded" then {discarded:metrics("perf/discarded-argument-chain"),fold:metrics("perf/let-fold"),
         tree:metrics("perf/args-before-unfold-tree"),bad:metrics("perf/short-circuit-and-bad")} elif $trial=="congruent" then {small:metrics("perf/magma-list-pair-n7")} else {} end)' \
    --rawfile a "$src/ci.tsv" --rawfile b "$src/second.tsv" "$src/ci.json" "$src/second.json"
