def delta($a;$b): {before:$a,after:$b,change_ppm:((($b/$a)-1)*1e6|round)};
def suite($r):
  {cases:$r[1],repeats:3,ns:delta($r[2];$r[3]),instructions:delta($r[5];$r[6]),peak_rss:delta($r[8];$r[9])};
def process($tool):
  map(select(.tool==$tool)) | {retired:(map(.retired)|add),peak:(map(.peak_rss)|max)};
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
{official:false,reference:"admission",candidate:"redex",revision:$a.revisions[1],cpu:$a.cpu,compiler:$a.compiler,
 wtn:{runs:$wt.runs,pairs:$wt.pairs,wins:$wt.wins,decls:$wt.decls,roots:$wt.roots,
      ns:delta($wt.admission_ns;$wt.trial_ns),lean_ns:$wt.lean_ns,vs_lean:$wt.vsLean},
 process:{visits:32,repeats:7,instructions:delta($before.retired;$after.retired),peak_rss:delta($before.peak;$after.peak)},
 budget:{goal_x:$wt.goal_x,max_ns:$wt.max_ns,trial_ns:$wt.trial_ns,remaining_x:($wt.trial_ns/$wt.max_ns),met:$wt.meets_target},
 ci:suite($table[2]),accepted:suite($table[0]),rejected:suite($table[1]),
 stream:{cases:($stream.cases|length),bytes:$stream.bytes,largest:$stream.largest,timed:false},
 context:($cost+{regression_query_bytes:$bytes,raw_over_query:($cost.raw_bytes/$bytes)}),
 checks:($checks|del(.lab,.arena,.cli))}
 | if $key=="all" then . elif has($key) then .[$key] else error("key") end
