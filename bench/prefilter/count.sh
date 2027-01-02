#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
kit=$PWD/.tools/blood/blood
base=.build/prefilter
mkdir -p "$base"
tmp=$(mktemp -d "$base/probes.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
build() (
    profile=$1
    . bench/scratch/profile.sh
    stage=$tmp/$1
    mkdir "$stage"
    cp -R src vendor package.blood package.lock workspace.blood "$stage/"
    apply_kernel "$stage"
    git apply --unidiff-zero --directory="$stage" -p1 bench/prefilter/count.patch
    cp bench/relay/{weigh,weigh_main}.blood "$stage/src/"
    cp bench/prefilter/probe.blood "$stage/vendor/leaner/src/"
    (cd "$stage"; "$kit" build blood_lean.weights.main --release --opt 2 --offline -o meter >&2)
    mv "$stage/meter" "$base/count-$1"
)
if [[ ${1:-} == --build ]]; then
    build compose
    build prefilter
    exit
fi
for file in .build/wtn/{Chain,Budget}.ndjson .build/arena-2027-01-01/{good/perf/magma-list-pair-n21,good/perf/ite-taken-branch,bad/perf/ite-taken-branch-bad}.ndjson; do
    name=$(basename "$file" .ndjson)
    digest=$(shasum -a 256 "$file" | cut -d' ' -f1)
    for p in compose prefilter; do "$base/count-$p" "$file" > "$tmp/$p.json"; done
    jq -sce --arg name "$name" --arg digest "$digest" '
      . as [$a,$b] |
      if ($a|{used,at,verdict})!=($b|{used,at,verdict}) or $a.calls<$b.calls or
         $a.calls-$b.calls!=$a.blocked-$b.blocked or
         $a.verdict!=(if $name=="ite-taken-branch-bad" then "TypeMismatch" else "accept" end)
      then error("dispatch") else {name:$name,sha256:$digest,before:$a,after:$b} end' "$tmp"/{compose,prefilter}.json >> "$tmp/rows"
done
jq -sce 'if length!=5 or .[-1].before.blocked<90000 or .[-1].after.blocked!=0 then error("coverage")
    else {order:["compose","prefilter"],workers:1,timing:false,rows:.} end' "$tmp/rows"
