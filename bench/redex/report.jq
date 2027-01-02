def delta($a;$b): {before:$a,after:$b,change_ppm:((($b/$a)-1)*1e6|round)};
def suite($r):
  {cases:$r[1],repeats:3,ns:delta($r[2];$r[3]),instructions:delta($r[5];$r[6]),peak_rss:delta($r[8];$r[9])};
def mid:
  sort | (length/2|floor) as $m |
  if length%2==1 then .[$m] else ((.[$m-1]+.[$m])/2|floor) end;
def paired:
  . as $v | [range(0;length;4) as $i |
    ($v[$i:$i+4] | sort_by(.tool) | .[2:]) as [$x,$y] |
    ($x.ns|mid) as $a | ($y.ns|mid) as $b |
    {module:$x.module,ppm:((($b/$a)-1)*1e6|round),win:($b<$a)}] |
  group_by(.module) | map((map(.ppm)|sort) as $p |
    {module:.[0].module,pairs:length,wins:(map(select(.win))|length),
     change_ppm:{q1:($p[:8]|mid),median:($p|mid),q3:($p[8:]|mid)}}) ;
def module_sum($field): group_by(.module)|map(map(.[$field][])|mid)|add;
def process($tool):
  map(select(.tool==$tool) | . as $r |
      .timed=[range(0;7) as $i | $r.load_ns[$i]+$r.ns[$i]+$r.identity_ns[$i]]) |
  {retired:(map(.retired)|add),peak:(map(.peak_rss)|max),
   load:module_sum("load_ns"),kernel:module_sum("ns"),identity:module_sum("identity_ns"),
   timed:module_sum("timed"),interfaces:(unique_by(.module)|map(.interfaces)|add)};
if length!=11 then error("arity") else . end |
. as [$wt,$a,$b,$ci,$cost,$checks,$stream,$board,$base,$old,$semantic] |
if ($wt.runs!=224 or $wt.pairs!=32 or $wt.decls!=3525 or $wt.roots!=24 or
    $wt.goal_x!=10000 or $wt.max_ns!=($wt.lean_ns/$wt.goal_x|floor) or
    $a.binaries!=$b.binaries or $a.binaries[:3]!=($old.binaries[:2]+[$base.lab]) or
    $a.binaries[3]!=$checks.lab or $ci.scope!="ci" or $ci.computer!=$a.cpu or
    $ci.system!=("macOS "+$a.os+" arm64") or $ci.compiler!=$a.compiler or
    $ci.control!=$base.arena or $ci.candidate!=$checks.arena or $a.source!=$ci.source or
    $ci.patch!=$a.patch or $checks.archive!=$base.archive or $checks.added!=$base.added or
    $checks.binders!=$base.binders or $checks.tools!=$base.tools or $checks.audit.beta!=39856 or
    ($profile=="fold" and ($checks.audit.fold!=49 or $checks.audit.joined!=2560)) or
    $checks.matched!=83318 or $checks.matched!=$semantic.matched or $checks.accepted!=$semantic.accepted or
    $checks.rejected!=$semantic.rejected or $checks.universal_equivalence!=$semantic.universal_equivalence or
    ($semantic.samples|map(.score.fast_disagreement)|add)!=0)
then error("protocol") else . end |
if ($stream.official!=false or $stream.stream!=true or $stream.arena!=$checks.arena or
    ($stream.cases|length)!=10 or $stream.cases!=($board.missing|map({name,sha256,bytes:.size,exit:0})) or
    $stream.bytes!=($stream.cases|map(.bytes)|add) or $stream.largest!=($stream.cases|map(.bytes)|max))
then error("stream") else . end |
($rows|split("\n")|.[1:-1]|map(split("\t")|[.[0]]+(.[1:]|map(tonumber)))) as $table |
if ($table|map(.[0]))!=["accepted","rejected","total"] or ($table|map(.[1]))!=[43,8,51]
then error("table") else . end |
($a.visits+$b.visits) as $visits |
($visits|process(2)) as $before | ($visits|process(3)) as $after |
if ($before.kernel!=$wt[$ref+"_ns"] or $after.kernel!=$wt.trial_ns or $before.interfaces!=320 or $after.interfaces!=320)
then error("phases") else . end |
{official:false,reference:$ref,candidate:$profile,revision:$a.revisions[1],cpu:$a.cpu,compiler:$a.compiler,
 wtn:{runs:$wt.runs,pairs:$wt.pairs,wins:$wt.wins,decls:$wt.decls,roots:$wt.roots,
      ns:delta($wt[$ref+"_ns"];$wt.trial_ns),lean_ns:$wt.lean_ns,vs_lean:$wt.vsLean},
 process:{visits:32,repeats:7,instructions:delta($before.retired;$after.retired),peak_rss:delta($before.peak;$after.peak)},
 phases:{interfaces:$after.interfaces,load_ns:delta($before.load;$after.load),
         kernel_roots_ns:delta($before.kernel;$after.kernel),identity_ns:delta($before.identity;$after.identity),
         combined_ns:delta($before.timed;$after.timed)},
 budget:{goal_x:$wt.goal_x,max_ns:$wt.max_ns,trial_ns:$wt.trial_ns,remaining_x:($wt.trial_ns/$wt.max_ns),met:$wt.meets_target},
 ci:suite($table[2]),accepted:suite($table[0]),rejected:suite($table[1]),
 stream:{cases:($stream.cases|length),bytes:$stream.bytes,largest:$stream.largest,timed:false},
 context:($cost+{regression_query_bytes:$bytes,raw_over_query:($cost.raw_bytes/$bytes)}),
 checks:($checks|del(.lab,.arena,.cli))}
 | if $profile=="fold" then
   .paired=($visits|paired) |
   if (.paired|map(.pairs))!=[16,16] or (.paired|map(.wins)|add)!=$wt.wins then error("pairs") else . end
   else . end
 | if $key=="all" then . elif has($key) then .[$key] else error("key") end
