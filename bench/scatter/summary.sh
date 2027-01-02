#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/scatter
jq -sce --arg patch "$(shasum -a 256 "$p/input.sha256" | cut -d' ' -f1)" '
  . as [$r,$h,$w,$p,$a,$b,$lib,$g,$t,$proof,$joint] | $joint.all as $all |
  [$a.visits[],$b.visits[]] as $visits |
  $r.rows[0] as $u | $r.rows[$r.selected] as $v |
  if $a.patch!=$patch or $b.patch!=$patch or $a.source!=$b.source or $a.binaries!=$b.binaries or
     $a.revisions[-1]!="c31f193bb9c620cdf50414f5c44331371f4748af" or $g.baseline==$g.candidate or
     $lib.order!=["bounded","scatter"] or $p.order!=$lib.order or $lib.samples_per_binary!=6 or
     $r.profile!="bounded" or $r.candidate!="scatter" or $r.selected!=13 or
     $r.timing!=false or $r.roots!=false or $r.bytes!=2097152 or
     $h.timing!=false or $h.profile!=$r.profile or $h.host!=$a.cpu or
     ($h.rows|map(.sha256))!=([$r.modules[].sha256]+[$g.sha256]) or
     $g.cpu!=$a.cpu or $g.os!=$a.os or $a.compiler!=$g.compiler or
     ($visits|length)!=128 or any($visits[]|select(.tool==2 or .tool==3);
       .workers!=8 or (.ns|length)!=7 or .interfaces<=0 or .peak_rss<=0) or
     $w.decls!=3525 or $w.roots!=24 or $w.runs!=224 or $w.pairs!=$p.all.pairs or $w.wins!=$p.all.wins or
     $joint.same_scored_binaries!=true or $joint.auxiliary.included or $all.runs!=448 or $all.pairs!=64 or
     $joint.repeat.paired_median_ppm!={Chain:$p.chain.ratio_ppm[1],Budget:$p.budget.ratio_ppm[1]} or
     $proof.rejected.scatter!=9 or $proof.rejected["kernel-ref"]!=9 or ($proof.roots|length)!=9 or
     $t.cases!=82 or $t.original!="accept" or $t.golden!=2330
  then error("scatter_scope") else
  {official:false,submitted:false,order:$p.order,platform:[$g.cpu,$g.os,$g.compiler],
   evidence:{proof:"bench/scatter/Slot.lean",code:"bench/scatter/slot.patch",
     reference:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/34/Efficient-Proof-Engines-with-Lambda-DAGs",
     scope:"sharing motivation only",model:"fixed prefix, fourth=4*i, i<8192",collision_check:"full key"},
   fixed:{instrumented:true,roots:false,timing:false,bytes:$r.bytes,variants:($r.rows|length),selected:$r.selected,
     lookups:[$u[1],$v[1]],same_prefix_evictions:[$u[4],$v[4]],repeats:[$u[7],$v[7]],change_ppm:$r.repeat_change_ppm},
   wtn:{workers:8,decls:$w.decls,roots:$w.roots,runs:$all.runs,wins:$all.wins,pairs:$all.pairs,
      lean_ns:$all.ns[0],ns:$all.ns[1:],x:$all.x,vs_lean:$all.lean_x,goal:$w.goal_x,met:($all.lean_x>=$w.goal_x),
      paired_median_ppm:$all.paired_median_ppm,peak_process_bytes:$all.peak_process_bytes,
      batches_x:[$joint.pilot.x,$joint.repeat.x],auxiliary:($joint.auxiliary|del(.hashes)),
      parse:false,cache:false,identity:false},
   mathlib:{stream:true,n:$lib.samples_per_binary,ns:$lib.mean_wall_ns,rss:$lib.max_rss,
      instructions:$lib.mean_instructions,x:$lib.wall_x,instruction_x:$lib.instruction_x},
   both_modules_faster:($all.paired_median_ppm|all(.[];.>1000000)),
   proof_replay:($proof|{declarations,roots:(.roots|length),rejected,interfaces}),checks:$t,verify:["make","-s","-f","bench/scatter/Makefile","verify-scatter"]}
  end' "$p"/{report,hot,total,pairs,kernel,repeat,library,mathlib,check,proof,joint}.json
