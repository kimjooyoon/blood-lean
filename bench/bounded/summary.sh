#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/bounded
jq -sce '
  . as [$r,$w,$p,$m,$x,$a,$b,$ci,$t] |
  [$a.visits[],$b.visits[]] as $v |
  if $w.decls!=3525 or $r.official or $r.stream!=true or $r.order!=$m.order or $r.samples_per_binary!=6 or $w.roots!=24 or $w.runs!=224 or $w.pairs!=32 or
     $w.runs!=$p.per_visit*$p.all.pairs or $w.wins!=$p.all.wins or $w.pairs!=$p.all.pairs or
     $p.order!=["frontier","bounded"] or $p.order!=$m.order or $p.official or $m.official or
     $m.mathlib or $m.matched!=51 or $m.candidate!=$ci.candidate or $m.baseline!=$ci.control or
     ($w.meets_target!=($w.vsLean>=10000)) or $w.vsLean!=$w.lean_ns/$w.trial_ns or
     $w.vs_frontier!=$w.frontier_ns/$w.trial_ns or
     $x!={archive:493,added:2,binders:1456} or $t.accepted!=14 or $t.rejected!=15 or
     $t.fixture.stopped==0 or $t.fixture.matched==0 or $t.roots!=8 or $t.timing or
     any(($t.fixture,$t.serial[]); .invalid!=0 or .fallback!=0 or .spent>64*.tried or
         .tried!=.matched+.stopped+.different or .max_grant>64) or ([$t.serial[].checked]|add)!=$w.decls or
     ($a.binaries!=$b.binaries) or ($a.patch!=$b.patch) or $a.cpu!=$ci.computer or ("macOS "+$a.os+" arm64")!=$ci.system or
     $a.compiler!=$ci.compiler or
     ($v|length)!=128 or any($v[]|select(.tool==2 or .tool==3); .workers!=8 or (.ns|length)!=7)
  then error("bounded_scope") else
  {official:false,order:$p.order,platform:[$ci.computer,$ci.system,$ci.compiler],
   mathlib:{n:$r.samples_per_binary,ns:$r.mean_wall_ns,rss:$r.max_rss,instructions:$r.mean_instructions,stream:true},
   mutations:($t|{roots,accepted,rejected}),build:["make","-f","bench/bounded/Makefile","verify-bounded"],
   wtn:{workers:8,decls:$w.decls,roots:$w.roots,runs:$w.runs,wins:$w.wins,pairs:$w.pairs,
     ns:[$w.frontier_ns,$w.trial_ns],x:$w.vs_frontier,lean_ns:$w.lean_ns,vs_lean:$w.vsLean,met:$w.meets_target,
     ratio_ppm:$p.all.ratio_ppm,peak_process_bytes:([2,3]|map(. as $i|[$v[]|select(.tool==$i)|.peak_rss]|max)),
     parse:false,cache:false,identity:false},local:$x,
   mac:{n:$m.matched,ns:$m.total.ns,instructions:$m.total.instructions,rss:$m.total.peak,mathlib:false}}
  end' "$src"/{library,wtn,pairs,effect,local,kernel,repeat,ci,test}.json
