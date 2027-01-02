#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tool=.build/round/compare
case "${1:-fold}" in
    fold) left=redex; right=fold; set -- ;;
    route) left=apart; right=route; set -- route ;;
    pivot) left=relay; right=pivot; set -- pivot ;;
    witness) left=pivot; right=witness; set -- witness ;;
    trail) left=witness; right=trail; set -- trail ;;
    fields) left=compose; right=fields; set -- fields ;;
    reserve) left=fields; right=reserve; set -- reserve ;;
    congruent) left=fields; right=congruent; set -- congruent ;;
    frontier) left=congruent; right=frontier; set -- frontier ;;
    compose) left=trail; right=compose; set -- compose ;;
    relay) left=route; right=relay; set -- relay ;;
    *) exit 2 ;;
esac
input=bench/$right/mathlib.json
tmp=$(mktemp -d ".build/$right/library.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$tool" mathlib-summary "$@" "$input" > "$tmp/result"
jq -es --arg a "$left" --arg b "$right" '
    . as [$raw,$summary,$left,$right,$host] |
    def avg: add / length | floor;
    ([$raw.before,$raw.after]) as $xs |
    ($xs|map(.wall_ns|avg)) as $wall |
    ($xs|map(.instructions|avg)) as $work |
    ($xs|map(.max_rss|max)) as $peak |
    $raw.cpu==$host.cpu and $raw.os==$host.os and $raw.compiler==$host.compiler and
    $raw.baseline==$left.arena and $raw.candidate==$right.arena and
    ([$left,$right]|all(.cases|any(.name=="mathlib" and .sha256==$raw.sha256 and .exit==0))) and
    ($xs|all(.exit==[0,0])) and $raw.order==[$a,$b,$b,$a] and
    ($a!="apart" or ($raw.peak_footprint|length)==4) and
    $summary=={official:false,stream:true,repeats:2,mean_wall_ns:$wall,mean_instructions:$work,
               peak_bytes:$peak,elapsed_x:($wall[0]/$wall[1]),instructions_x:($work[0]/$work[1]),
               peak_after_over_before:($peak[1]/$peak[0])}' "$input" "$tmp/result" \
    "bench/$left/stream.json" "bench/$right/stream.json" "bench/$right/kernel.json" >/dev/null
for m in '.official=true' '.sha256=("b"*64)' '.before.exit[0]=1' '.after.instructions[1]=0' \
    '.order|=sort' '.baseline=.candidate' '.after.max_rss|=.[0:1]' '.before.wall_ns[1]=0'; do
    jq -c "$m" "$input" > "$tmp/mutant"
    if "$tool" mathlib-summary "$@" "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q '^mathlib_' "$tmp/err"
done
