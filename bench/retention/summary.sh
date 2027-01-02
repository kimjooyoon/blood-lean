#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/retention
jq -sce -f "$src/owners.jq" "$src"/{owners,owned,report}.json bench/frontier/timing.json | cmp - "$src/dispatch.json"
jq -ce --slurpfile pin bench/frontier/timing.json -f "$src/report.jq" "$src/trace.json" | cmp - "$src/report.json"
jq -sce '
  . as [$r,$w,$p,$m,$x,$a,$b,$ci] |
  [$a.visits[],$b.visits[]] as $v |
  if $w.decls!=$r.decls or $w.roots!=24 or $w.runs!=224 or $w.pairs!=32 or
     $w.runs!=$p.per_visit*$p.all.pairs or $w.wins!=$p.all.wins or $w.pairs!=$p.all.pairs or
     $p.order!=["frontier","retention"] or $p.order!=$m.order or $p.official or $m.official or
     $m.mathlib or $m.matched!=51 or $m.candidate!=$ci.candidate or $m.baseline!=$ci.control or
     ($w.meets_target!=($w.vsLean>=10000)) or $w.vsLean!=$w.lean_ns/$w.trial_ns or
     $w.vs_frontier!=$w.frontier_ns/$w.trial_ns or
     $x!={archive:493,added:2,binders:1456} or
     ($v|length)!=128 or any($v[]|select(.tool==2 or .tool==3); .workers!=8 or (.ns|length)!=7)
  then error("retention_scope") else
  {official:false,order:$p.order,submitted:false,platform:[$ci.computer,$ci.system,$ci.compiler],
   fixed:{instrumented:$r.instrumented,roots:$r.roots,speed:$r.speed,workers:$r.workers,
     unit_slots:$r.unit_slots,choices:$r.choices,budget:$r.budget,bytes:$r.per_module_bytes,
     scales:$r.allocation,repeats:[$r.baseline.repeats,$r.chosen.repeats],price:$r.price,bound:$r.lower_bound},
   wtn:{workers:8,decls:$w.decls,roots:$w.roots,runs:$w.runs,wins:$w.wins,pairs:$w.pairs,
     ns:[$w.frontier_ns,$w.trial_ns],x:$w.vs_frontier,lean_ns:$w.lean_ns,vs_lean:$w.vsLean,met:$w.meets_target,
     ratio_ppm:$p.all.ratio_ppm,peak_process_bytes:([2,3]|map(. as $i|[$v[]|select(.tool==$i)|.peak_rss]|max)),
     parse:false,cache:false,identity:false},local:$x,
   mac:{matched:$m.matched,ns:$m.total.ns,instructions:$m.total.instructions,peak_bytes:$m.total.peak,mathlib:false}}
  end' "$src"/{report,wtn,pairs,effect,local,kernel,repeat,ci}.json
