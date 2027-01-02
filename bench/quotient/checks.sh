#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/quotient
out=.build/quotient
tmp=$(mktemp -d "$out/checks.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
sha() {
    shasum -a 256 "$1" | cut -d' ' -f1
}
scope=${1:-extras}
case "$scope" in extras|ci) ;; *) exit 2 ;; esac
input=${FILE:-$dir/$scope.json}
baseline=$(sha .build/admission/arena)
arena=$(sha "$out/arena")
"$out/measure" table "$input" total > "$tmp/table"
jq -e --arg s "$scope" --arg base "$baseline" --arg test "$arena" '
    if .scope==$s and .control==$base and .candidate==$test then true
    else error("measurement_binary_mismatch") end' "$input" >/dev/null
sh bench/scratch/check.sh quotient > "$tmp/archive"
sh agent/test.sh quotient > "$tmp/tools"
jq -sce --arg lab "$(sha "$out/lab-trial")" --arg arena "$arena" --arg baseline "$baseline" --arg scope "$scope" '
    . as [$a,$t,$s,$x] |
    if length!=4 or $x.scope!=$scope or $x.control!=$baseline or $x.candidate!=$arena or
       ($x.cases|length)!=(if $scope=="ci" then 51 else 10 end) or
       ($x.cases | all(.[]; . as $case | all(.before,.after;.exit==[$case.expected,$case.expected,$case.expected]))|not)
    then error("binaries") else
       $a+{lab:$lab,arena:$arena,baseline:$baseline,mathlib:($x.cases|any(.[];.name=="mathlib")),
           matched:$s.matched,accepted:$s.accepted,rejected:$s.rejected,
           fast_attempted:($s.samples|map(.score.fast_attempted)|add),
           fast_accepted:($s.samples|map(.score.fast_accepted)|add),
           universal_equivalence:$s.universal_equivalence,tools:$t}
    end' "$tmp/archive" "$tmp/tools" bench/semantics.json "$input"
