#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/admission
out=.build/admission
tmp=$(mktemp -d "$out/checks.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
sha() {
    shasum -a 256 "$1" | cut -d' ' -f1
}
input=${FILE:-$dir/extras.json}
"$out/measure" table "$input" total > "$tmp/extras"
sh bench/scratch/check.sh admission > "$tmp/archive"
sh agent/test.sh admission > "$tmp/tools"
jq -sce --arg lab "$(sha "$out/lab-trial")" --arg arena "$(sha "$out/arena")" --arg baseline "$(sha "$out/arena-696")" '
    . as [$a,$t,$s,$x] |
    if length!=4 or $x.scope!="extras" or $x.control!=$baseline or $x.candidate!=$arena or
       ($x.cases|length)!=10 or
       ($x.cases | all(.[];.after.exit==[0,0,0] and .before.exit==[0,0,0])|not)
    then error("binaries") else
       $a+{lab:$lab,arena:$arena,baseline:$baseline,mathlib:($x.cases|any(.[];.name=="mathlib")),
           matched:$s.matched,accepted:$s.accepted,rejected:$s.rejected,
           fast_attempted:($s.samples|map(.score.fast_attempted)|add),
           fast_accepted:($s.samples|map(.score.fast_accepted)|add),
           universal_equivalence:$s.universal_equivalence,tools:$t}
    end' "$tmp/archive" "$tmp/tools" bench/semantics.json "$input"
