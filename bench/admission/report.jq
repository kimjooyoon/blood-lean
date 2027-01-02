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
      {previous:(.[1].ns|mid),current:(.[2].ns|mid),candidate:(.[3].ns|mid),lower:(.[2].retired>.[3].retired)}
    end];
def site($x): {lookups:$x.eligible,values:$x.value,types:$x.type_hit};
def suite:
  def side($n): {ns:map(.[$n].wall_ns|mid)|add,retired:map(.[$n].instructions|mid)|add,
                 rss:map(.[$n].max_rss|max)|max};
  side("before") as $a | side("after") as $b |
  {cases:length,repeats:3,wall_wins:map(select((.after.wall_ns|mid)<(.before.wall_ns|mid)))|length,
   instruction_wins:map(select((.after.instructions|mid)<(.before.instructions|mid)))|length,
   ns:delta($a.ns;$b.ns),retired:delta($a.retired;$b.retired),peak_rss:delta($a.rss;$b.rss)};
if length!=14 then error("arity") else . end |
. as [$wt,$full,$ledger,$a,$b,$release,$checks,$base,$math,$semantic,$ci,$extras,$ci_cost,$extras_cost] |
if ($a.revisions!=$b.revisions or $a.binaries!=$b.binaries or
    $a.binaries[:3]!=([$base.binaries[0]]+$base.binaries[2:]) or
    $math.binaries[1]!=$release.binaries[0] or $release.binaries[1]!=$checks.arena or
    $a.binaries[3]!=$checks.lab or $a.patch!=$b.patch or $a.patch!=$release.patch or
    $a.source!=$b.source or $a.source!=$release.source or
    $a.compiler!=$release.compiler or $a.cpu!=$release.cpu or $a.os!=$release.os or
    ($wt|.module!="total" or .runs!=224 or .pairs!=32 or .decls!=3525 or .roots!=24) or
    $ci.scope!="ci" or $extras.scope!="extras" or ($ci.cases|length)!=51 or ($extras.cases|length)!=10 or
    $ci.control!=$extras.control or $ci.control!=$checks.baseline or
    (all($ci,$extras;.candidate==$checks.arena and .source==$a.source and .patch==$a.patch and
      .computer==$a.cpu and .compiler==$a.compiler and .system==("macOS "+$a.os+" arm64"))|not) or
    $checks.archive!=493 or $checks.added!=2 or $checks.binders!=1456 or $checks.mathlib!=true or
    $checks.accepted!=$semantic.accepted or $checks.rejected!=$semantic.rejected or
    $checks.universal_equivalence!=$semantic.universal_equivalence or
    $checks.fast_accepted!=($semantic.samples|map(.score.fast_accepted)|add) or
    $checks.matched!=$semantic.matched or $checks.matched!=83318 or
    $checks.fast_attempted!=($semantic.samples|map(.score.fast_attempted)|add) or
    ($semantic.samples|map(.score.fast_disagreement)|add)!=0 or
    $ledger.decls!=$wt.decls or $ledger.roots!=$wt.roots)
then error("protocol") else . end |
($a.visits+$b.visits) as $visits |
($visits|map(select(.tool==2))|sample) as $left |
($visits|map(select(.tool==3))|sample) as $right |
($visits|cycles) as $cycles |
if $left.ns!=$wt.stream_ns or $right.ns!=$wt.trial_ns or
   ($cycles|length)!=$wt.pairs or ($cycles|map(select(.candidate<.current))|length)!=$wt.wins or
   ($visits|map(select(.tool==0))|module_sum("ns"))!=$wt.lean_ns or
   ($visits|map(select(.tool==1))|module_sum("ns"))!=$wt.pr696_ns
then error("pooled") else . end |
{
 official:false,reference:"stream",candidate:"admission",cpu:$a.cpu,compiler:$a.compiler,
 wtn:{runs:$wt.runs,decls:$wt.decls,roots:$wt.roots,pairs:$wt.pairs,wins:$wt.wins,
   ns:delta($wt.stream_ns;$wt.trial_ns),vs_lean:$wt.vsLean,lean_ns:$wt.lean_ns,pr696_ns:$wt.pr696_ns,vs_696:$wt.vs696,
   paired_median_ratio:($cycles|map(.current/.candidate)|sort|(.[15]+.[16])/2)},
 process:{visits:$wt.pairs,repeats:7,
   instruction_wins:($cycles|map(select(.lower))|length),
   retired:delta($left.retired;$right.retired),peak_rss:delta($left.peak_rss;$right.peak_rss),
   load_ns:delta($left.load_ns;$right.load_ns),identity_ns:delta($left.identity_ns;$right.identity_ns)},
 cache:{reads:delta($ledger.reads[0];$ledger.reads[1]),writes:delta($ledger.writes[0];$ledger.writes[1]),
   displaced:delta($ledger.displaced[0];$ledger.displaced[1]),hits:$ledger.hits,
   eval:$ledger.eval,infer:$ledger.infer,nodes:$ledger.nodes,sites:($ledger.sites|map(site(.control)))},
 mathlib:{pairs:$full.pairs,wall_wins:$full.wall_wins,instruction_wins:$full.instruction_wins,
   ns:delta($full.wall_ns[0];$full.wall_ns[1]),retired:delta($full.instructions[0];$full.instructions[1]),
   peak_rss:delta($full.peak_rss[0];$full.peak_rss[1])},
 context:{ci:$ci_cost,extras:$extras_cost},
 direct:{control:696,rev:$a.revisions[0],
         wtn:{pairs:$wt.pairs,wins:($cycles|map(select(.candidate<.previous))|length),
              ns:delta($wt.pr696_ns;$wt.trial_ns)},
         ci:($ci.cases|suite),extras:($extras.cases|suite),
         mathlib:($extras.cases|map(select(.name=="mathlib"))|suite)},
 checks:($checks|del(.lab,.arena,.baseline))
} | if $key=="all" then . elif has($key) then .[$key] else error("key") end
