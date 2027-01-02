def rows: split("\n")|.[1:]|map(select(length>0)|split("\t"));
def round4: .*10000|round/10000;
def size: tojson|utf8bytelength+1;
def pair($k): [.[$k],.[$k+1]]|map(tonumber);
def summary($k):
    [.[0][$k],.[1][$k]]|map(tonumber)|add/2|round;
def joinrow:
    if .[0][0:2]!=.[1][0:2] then error("apart_order") else
    {name:.[0][0],n:(.[0][1]|tonumber),ns:[summary(2),summary(3)],x:(summary(2)/summary(3)|round4),
     work:[summary(5),summary(6)],rss:[(map(.[8]|tonumber)|max),(map(.[9]|tonumber)|max)]} end;
. as [$ci,$second,$w,$audit,$lib,$cases,$transport,$prior] |
([$a,$b]|map(rows)|transpose|map(joinrow)) as $rows |
($rows|map(select(.n==1))) as $inputs |
($rows|map(select(.n>1))|INDEX(.name)) as $totals |
$totals.total as $x |
{official:false,profiles:["nested","apart"],
 mac:{cases:$x.n,wall_ns:$x.ns,x:$x.x,instructions:$x.work,peak_rss:$x.rss},
 wtn:{decls:$w.decls,roots:$w.roots,runs:$w.runs,
   ns:[$w.nested_ns,$w.trial_ns],lean_ns:$w.lean_ns,vs_lean:($w.vsLean|round4),x:($w.vs_nested|round4),
   goal_x:$w.goal_x,met:$w.meets_target}} as $speed |
if $ci.scope!="ci" or ($ci|del(.cases))!=($second|del(.cases)) or
   $ci.candidate!=$lib.arena or $ci.control==$ci.candidate or
   $w.runs!=224 or $w.roots!=24 or $w.decls!=3525 or $w.goal_x!=10000 or
   $w.meets_target!=($w.trial_ns<=$w.max_ns) or $w.max_ns!=($w.lean_ns/$w.goal_x|floor) or
   ($inputs|length)!=51 or $x.n!=51 or $totals.rejected.n!=8 or $totals.accepted.n!=43 or
   $audit.files!=495 or $audit.accept!=258 or $audit.reject!=237 or
   ($audit.compared|length)!=13 or any($audit.compared[];.reference!="TypeMismatch") or
   ($cases.cases|length)!=12 or ($transport.cases|map(.exit))!=[0,0,1,1]
then error("apart_scope") else
[{id:"apart-speed",body:$speed},
 {id:"apart-classes",body:{order:$speed.profiles,mac:true,batches:2,ns:"mean_of_batch_sums_of_case_medians",
    rss:"max_of_batch_peaks",rows:[$totals.accepted,$totals.rejected],
    batches_ns:([$a,$b]|map(rows|map(select(.[1]!="1")|{key:.[0],value:pair(2)})|from_entries))}},
 {id:"apart-focus",body:{order:$speed.profiles,prior:$prior.run,rows:[$inputs[]|
     select(.name as $n|$prior.instructions.selected|map(.name)|index($n))],
    next_work:($inputs|sort_by(.work[1])|reverse|.[0:4]|map([.name,.work[1]]))}},
 {id:"apart-wtn",body:{order:["lean","nested","apart"],unit:"ns",scope:"kernel+roots",reuse_verdict:false,pairs:$w.pairs,wins:$w.wins,
   rows:[$modules|rows[]|{name:.[0],decls:(.[1]|tonumber),roots:(.[2]|tonumber),runs:(.[3]|tonumber),
      ns:([.[4],.[6],.[7]]|map(tonumber))}],goal_ns:$w.max_ns,make:"apart-kernel"}},
 {id:"apart-checks",body:{archive:($audit|del(.compared)),stream:{count:($lib.cases|length),bytes:$lib.bytes,largest:$lib.largest},
   compared:($audit.compared|group_by(.primary)|map({key:.[0].primary,value:length})|from_entries),reference:"substitution",
   transport:($transport.cases|map(.exit)),make:["apart-audit","apart-controls","apart-coverage","apart-stream","apart-check","apart-proof"]}},
 {id:"apart-controls",body:{engines:$cases.engines,columns:["name","exit","primary"],rows:[$cases.cases[]|[.name,.exit,.primary]]}},
 {id:"apart-rule",body:{requires:["typed_body","same_inductive","first_different_argument","same_data_type","nonzero_sort"],
   field:["same_constructor","equal_parameters","first_difference"],leaves:["distinct_small_naturals","stuck_projection_vs_recursor"],
   stuck:["multi_constructor","no_eta","major_path_to_bound_local"],otherwise:"substitution",limit:{fields:64,path:4096},
   proof:"bench/apart/Separation.lean",scope:"partial_views_of_common_normal_form",full_equivalence:false}},
 {id:"apart-basis",body:{rules:["https://lean-lang.org/doc/reference/latest/The-Type-System/","https://lean-lang.org/doc/reference/latest/The-Type-System/Inductive-Types/"],
   context:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/67/Consolidating-Equality-in-a-Proof-Irrelevant-Universe",
   inversion:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/85/Definitional-Inversion-Without-Normalisation",scope:"research_context",new_equality_rule:false,propositional_disequality:false}},
 {id:"apart-cost",body:{query:"apart-speed",calls:1,metric:"utf8",cli_bytes:($speed|size),ci_bytes:($raw|utf8bytelength),
   scope:"summary_vs_two_raw_ci_batches",wire:"bench/apart/wire.json",workload_speedup:false}},
 {id:"apart-build",body:{profile:$speed.profiles,compiler:$ci.compiler,host:$ci.computer,build:[$ci.control,$ci.candidate],
   input:$ci.patch,table:["bench/apart/ci.tsv","bench/apart/second.tsv"],make:["apart-ci","apart-rebuild","apart-dist"]}}] |
 if (.[2].body.rows|length)!=3 or any(.[];.body|size>1024) then error("apart_pages") else
 [{id:"apart",body:{v:1,profile:"apart",official:false,next:map(.id)}}]+. end end
