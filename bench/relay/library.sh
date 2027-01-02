#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-relay}
case "$profile" in
    relay) parent=route ;;
    pivot) parent=relay ;;
    witness) parent=pivot ;;
    trail) parent=witness ;;
    compose) parent=trail ;;
    fields) parent=compose ;;
    reserve|congruent) parent=fields ;;
    frontier) parent=congruent ;;
    bounded) parent=frontier ;;
    scatter) parent=bounded ;;
    span) parent=bounded ;;
    horner) parent=bounded ;;
    *) exit 2 ;;
esac
src=bench/$profile
for trial in "$src"/mathlib{,2,3}.json; do
    .build/round/compare mathlib-summary "$profile" "$trial" >/dev/null
done
jq -sce --arg a "$parent" --arg b "$profile" --slurpfile host "$src/kernel.json" '
    def avg: add/length|floor;
    def pair($field;f): [([.[].before[$field][]]|f),([.[].after[$field][]]|f)];
    def stamp: del(.peak_footprint,.before,.after);
    if (length!=3 or (map(stamp)|unique|length)!=1 or (unique|length)!=3 or
        .[0].cpu!=$host[0].cpu or .[0].os!=$host[0].os or .[0].compiler!=$host[0].compiler or
        any(.[]; (.peak_footprint|length)!=4 or .order!=[$a,$b,$b,$a]))
    then error("mathlib_scope") else
    {official:false,stream:true,order:[$a,$b],batches:length,samples_per_binary:(2*length),
     mean_wall_ns:pair("wall_ns";avg),mean_instructions:pair("instructions";avg),
     max_rss:pair("max_rss";max),wall_range_ns:pair("wall_ns";[min,max]),
     instruction_range:pair("instructions";[min,max])}
    | .+{wall_x:(.mean_wall_ns[0]/.mean_wall_ns[1]),instruction_x:(.mean_instructions[0]/.mean_instructions[1])}
    end' "$src"/mathlib{,2,3}.json
