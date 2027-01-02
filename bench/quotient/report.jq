def delta($a;$b):
  {before:$a,after:$b,ratio:($a/$b),change_ppm:(1e6*($b/$a-1)|round)};
def mid:
  sort | (length/2|floor) as $m |
  if length%2==1 then .[$m] else ((.[$m-1]+.[$m])/2|floor) end;
def module_sum($field): group_by(.module)|map(map(.[$field][])|mid)|add;
def sample:
  {ns:module_sum("ns"),load_ns:module_sum("load_ns"),
   identity_ns:module_sum("identity_ns"),retired:map(.retired)|add,peak_rss:map(.peak_rss)|max};
def cycles:
  . as $r | [range(0;length;4) as $i | $r[$i:$i+4]|sort_by(.tool)|
    if map(.tool)!=[0,1,2,3] then error("cycle") else
      {current:(.[2].ns|mid),candidate:(.[3].ns|mid),lower:(.[2].retired>.[3].retired)}
    end];
def suite:
  def side($n): {ns:map(.[$n].wall_ns|mid)|add,retired:map(.[$n].instructions|mid)|add,
                 rss:map(.[$n].max_rss|max)|max};
  side("before") as $a | side("after") as $b |
  {cases:length,repeats:3,wall_wins:map(select((.after.wall_ns|mid)<(.before.wall_ns|mid)))|length,
   instruction_wins:map(select((.after.instructions|mid)<(.before.instructions|mid)))|length,
   ns:delta($a.ns;$b.ns),retired:delta($a.retired;$b.retired),peak_rss:delta($a.rss;$b.rss)};
def compact($raw;$cost):
  ($cost.raw_bytes) as $n |
  $cost + {regression_query_bytes:$raw,raw_over_query:($n/$raw)};
def work_total:
  map(.work) | . as $rows | .[0] | with_entries(.key as $k | .value=($rows|map(.[$k])|add));
if length!=17 then error("arity") else . end |
. as [$wt,$a,$b,$checks,$base,$original,$semantic,$ci,$extras,$ci_cost,$extras_cost,$work,$history,$new,$raw,$new_ci,$rebuilt] |
if (($work|length)!=5 or ($history|length)!=5 or
    (all(range(0;5);. as $i | $work[$i] as $u | $history[$i] as $v |
      $u.module==$v.module and $u.export_sha256==$v.export_sha256 and $u.roots==$v.roots and
      $u.decls==$v.decls and $u.work.nodes==$v.candidate.nodes and $u.work.fallback==$v.candidate.fallback and
      ($u.work|.probes==.empty+.skipped+.aliases+.equal_hash and .queries==.app+.other+.binder))|not))
then error("work") else . end |
if ($raw.revisions!=$a.revisions or $raw.binaries[:3]!=$a.binaries[:3] or $raw.binaries[3]==$a.binaries[3] or
    $raw.binaries[3]!=$rebuilt.lab or $new_ci.candidate!=$rebuilt.arena or $new_ci.control!=$rebuilt.baseline or
    $raw.cpu!=$a.cpu or $raw.os!=$a.os or $raw.compiler!=$a.compiler or $raw.lean!=$a.lean or
    $new_ci.system!=$ci.system or $new_ci.computer!=$ci.computer or $new_ci.compiler!=$ci.compiler or
    $new_ci.scope!="ci" or $new_ci.candidate==$ci.candidate or $rebuilt.mathlib or
    ($rebuilt|del(.arena,.lab,.baseline,.mathlib))!=($checks|del(.arena,.lab,.baseline,.mathlib)) or
    $new.runs!=112 or $new.pairs!=16 or $new.decls!=$wt.decls or $new.roots!=$wt.roots)
then error("rebuild") else . end |
if ($a.revisions!=$b.revisions or $a.binaries!=$b.binaries or
    $a.binaries[:3]!=($original.binaries[:2]+[$base.lab]) or
    $a.binaries[3]!=$checks.lab or $a.patch!=$b.patch or $a.source!=$b.source or
    ($wt|.module!="total" or .runs!=224 or .pairs!=32 or .decls!=3525 or .roots!=24) or
    $ci.scope!="ci" or $extras.scope!="extras" or ($ci.cases|length)!=51 or ($extras.cases|length)!=10 or
    $ci.control!=$base.arena or $ci.control!=$checks.baseline or $ci.control!=$extras.control or
    (all($ci,$extras;.candidate==$checks.arena and .source==$a.source and .patch==$a.patch and
      .computer==$a.cpu and .compiler==$a.compiler and .system==("macOS "+$a.os+" arm64"))|not) or
    ($checks|del(.lab,.arena,.baseline))!=($base|del(.lab,.arena,.baseline)) or
    $checks.matched!=$semantic.matched or $checks.matched!=83318 or
    $checks.universal_equivalence!=$semantic.universal_equivalence or
    ($semantic.samples|map(.score.fast_disagreement)|add)!=0 or
    ($extras.cases|map(select(.name=="mathlib"))|length)!=1)
then error("protocol") else . end |
($a.visits+$b.visits) as $visits |
($visits|map(select(.tool==2))|sample) as $left |
($visits|map(select(.tool==3))|sample) as $right |
($visits|cycles) as $cycles |
if $left.ns!=$wt.admission_ns or $right.ns!=$wt.trial_ns or
   $wt.goal_x!=10000 or $wt.max_ns!=($wt.lean_ns/$wt.goal_x|floor) or
   $wt.meets_target!=($wt.trial_ns<=$wt.max_ns) or
   ($cycles|length)!=$wt.pairs or ($cycles|map(select(.candidate<.current))|length)!=$wt.wins or
   ($visits|map(select(.tool==0))|module_sum("ns"))!=$wt.lean_ns or
   ($visits|map(select(.tool==1))|module_sum("ns"))!=$wt.pr696_ns
then error("pooled") else . end |
{
 official:false,reference:"admission",candidate:"quotient",revision:$a.revisions[1],cpu:$a.cpu,compiler:$a.compiler,
 wtn:{runs:$wt.runs,decls:$wt.decls,roots:$wt.roots,pairs:$wt.pairs,wins:$wt.wins,
      ns:delta($left.ns;$right.ns),lean_ns:$wt.lean_ns,vs_lean:$wt.vsLean,
      paired_median_ratio:($cycles|map(.current/.candidate)|sort|(length/2|floor) as $m| (.[($m-1)]+.[$m])/2)},
 work:($work|map(select(.module=="Chain" or .module=="Budget"))|work_total),
 rebuild:{mathlib:false,wtn:{runs:$new.runs,pairs:$new.pairs,wins:$new.wins,ns:delta($new.admission_ns;$new.trial_ns),
                             vs_lean:$new.vsLean,lean_ns:$new.lean_ns},
          ci:($new_ci.cases|suite)},
 budget:{goal_x:$wt.goal_x,lean_ns:$wt.lean_ns,max_ns:$wt.max_ns,trial_ns:$wt.trial_ns,
         remaining_x:($wt.trial_ns/$wt.max_ns),met:$wt.meets_target},
 process:{visits:($cycles|length),repeats:7,instruction_wins:($cycles|map(select(.lower))|length),
          retired:delta($left.retired;$right.retired),peak_rss:delta($left.peak_rss;$right.peak_rss),
          load_ns:delta($left.load_ns;$right.load_ns),identity_ns:delta($left.identity_ns;$right.identity_ns)},
 ci:($ci.cases|suite),extras:($extras.cases|suite),
 mathlib:($extras.cases|map(select(.name=="mathlib"))|suite),
 context:{ci:compact($ci_bytes;$ci_cost),extras:compact($extras_bytes;$extras_cost)},
 checks:($checks|del(.lab,.arena,.baseline))
} | if $key=="all" then . elif has($key) then .[$key] else error("key") end
