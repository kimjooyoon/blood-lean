#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-reserve}
case "$profile" in reserve|congruent) parent=fields ;; frontier) parent=congruent ;; *) exit 2 ;; esac
src=bench/$profile
shasum -a 256 -c -s "$src/input.sha256"
jq -sce --arg profile "$profile" --arg parent "$parent" --slurpfile base "bench/$parent/kernel.json" --slurpfile stream "bench/$parent/stream.json" '
    . as [$mac,$k,$w,$p,$lib,$checks,$ci,$run] |
    if $mac.official or $w.decls!=3525 or $w.roots!=24 or $w.wins!=$p.all.wins or $w.pairs!=$p.all.pairs or
       $w.runs!=($w.pairs*$p.per_visit) or $p.order!=$mac.order or $lib.order!=$mac.order or
       $k.binaries[2]!=$base[0].binaries[3] or $k.binaries[3]==$k.binaries[2] or
       ($k.visits|map([.module,.export_sha256,.checked,.roots,.tool]))!=($base[0].visits|map([.module,.export_sha256,.checked,.roots,.tool])) or
       $checks.cases!=$stream[0].cases or $checks.arena!=$mac.candidate or $stream[0].arena!=$mac.baseline or
       $ci.control!=$mac.baseline or $ci.candidate!=$mac.candidate or $ci.source!=$k.source or $ci.patch!=$k.patch or
       $run.baseline!=$mac.baseline or $run.candidate!=$mac.candidate or $lib.samples_per_binary!=6
    then error($profile+"_scope") else
    {official:false,submitted:false,order:$mac.order,mac:{n:$mac.matched,ns:$mac.total.ns,rss:$mac.total.peak,
        instructions:$mac.total.instructions},wtn:($w|{decls,roots,runs,ns:[.[$parent+"_ns"],.trial_ns],
        x:.["vs_"+$parent],lean_ns,pairs,wins,met:.meets_target} + (if $profile=="congruent" or $profile=="frontier" then {vs_lean:.vsLean} else {} end)),mathlib:{n:$lib.samples_per_binary,
        ns:$lib.mean_wall_ns,rss:$lib.max_rss,instructions:$lib.mean_instructions},
        build:["make","-f","bench/"+$profile+"/Makefile","verify-"+$profile]} end' \
    "$src"/{effect,kernel,wtn,pairs,library,stream,ci,mathlib}.json
