def middle: sort | length as $n | ((.[($n-1)/2|floor]+.[$n/2|floor])/2|floor);
def positive: type=="number" and .>0 and floor==.;
def valid($pins):
    .official==false and .patch==$patch and (.visits|length)==64 and
    (.binaries|unique|length)==4 and all(.binaries[];test("^[a-f0-9]{64}$")) and
    all(.visits[]; . as $v |
        ($pins|map(select(.module==$v.module))|first) as $m |
        .checked==$m.decls and .export_sha256==$m.sha256 and
        .roots==(if .module=="Chain" then 17 else 7 end) and
        (.ns|length)==7 and (.load_ns|length)==7 and
        all(.ns[],.load_ns[];positive) and
        (.tool<2 or (.workers==8 and .interfaces>0 and .peak_rss>0 and
          (.identity_ns|length)==7 and all(.identity_ns[];positive))));
def bytool($rows;f):
    [2,3]|map(. as $tool | [$rows[]|select(.tool==$tool)]|f);
def stage($rows;$phase):
    bytool($rows;. as $visits|["Chain","Budget"]|map(. as $m|
        [$visits[]|select(.module==$m)|.[$phase][]]|middle)|add);
def trace:
    . as $r | .slot_bytes==16 and (.counts|length)==2 and (.ids|test("^[a-f0-9]{64}$")) and
    .counts[0].entries>=.counts[1].entries and .counts[0].capacity>=.counts[1].capacity and
    (.hint==0 or .hint==.bytes) and
    all(.counts[]; .capacity>.entries and .entries>0 and .entries<=$r.expressions and
      .steps[0][0]==0 and .steps[-1][3]==.capacity and
      ([.steps[][3]]|unique)==[.steps[][3]]);
def stats: {module,block,hint,expressions,entries:[.counts[].entries],bytes:[.counts[].capacity*.slot_bytes]};
def wtn_table:
    map(select(.module!="Golden")|stats)|group_by(.block)|
    map({block:.[0].block,expressions:(map(.expressions)|add),
         entries:(map(.entries)|transpose|map(add)),bytes:(map(.bytes)|transpose|map(add))});
. as [$a,$b,$w,$p,$g,$h,$i,$lib,$quick,$large,$corpus,$proof,$cases,$timing] |
[$a.visits[],$b.visits[]] as $rows |
[$g,$h,$i] as $libraw |
if ($a|del(.visits))!=($b|del(.visits)) or $a.visits==$b.visits or
    any($a,$b;valid($timing.rows)|not) or
    $a.revisions[-1]!="c31f193bb9c620cdf50414f5c44331371f4748af" or
    $w.decls!=3525 or $w.roots!=24 or $w.runs!=224 or $w.pairs!=32 or $p.all.wins!=$w.wins or
    $p.order!=["bounded","span"] or $lib.order!=$p.order or
    $lib.samples_per_binary!=6 or $a.cpu!=$g.cpu or $a.compiler!=$g.compiler or $a.os!=$g.os or
    ($quick|length)!=6 or ($large|length)!=6 or
    any(($quick+$large)[]; trace|not) or
    ([$quick[]|select(.block==1048576 and .module!="Golden")|.sha256])!=[$timing.rows[].sha256] or
    ([$large[]|select(.module=="mathlib")|.sha256]|unique)!=[$g.sha256] or
    ([$large[]|select(.module=="mathlib")|.ids]|unique|length)!=1 or
    $proof.rejected!={"kernel-ref":6,span:6} or ($proof.roots|length)!=6 or
    $corpus.mismatches!=0 or $corpus.inputs!=258 or $cases.cases!=82 or $cases.golden!=2330
then error("span_scope") else
{official:false,submitted:false,order:$p.order,platform:[$g.cpu,$g.os,$g.compiler],
 change:"parser only",model:"deferred registration with ordered child representatives; bounded occupancy",
 proof:{source:"bench/span/Span.lean",roots:($proof.roots|length),rejected:$proof.rejected,interfaces:$proof.interfaces},
 wtn:{workers:8,decls:$w.decls,roots:$w.roots,runs:$w.runs,wins:$w.wins,pairs:$w.pairs,
      lean_ns:$w.lean_ns,ns:[$w.bounded_ns,$w.trial_ns],x:$w.vs_bounded,vs_lean:$w.vsLean,
      paired_ppm:$p.all.ratio_ppm,peak_process_bytes:bytool($rows;map(.peak_rss)|max),
      goal:$w.goal_x,met:$w.meets_target,parse:false,cache:false,identity:false},
 separate:{load_ns:stage($rows;"load_ns"),identity_ns:stage($rows;"identity_ns")},
 mathlib:{stream:true,n:$lib.samples_per_binary,ns:$lib.mean_wall_ns,rss:$lib.max_rss,
      max_footprint:([0,1]|map(. as $j | [$libraw[].peak_footprint[$j,3-$j]]|max)),
      instructions:$lib.mean_instructions,x:$lib.wall_x,instruction_x:$lib.instruction_x,
      wall_wins:([$libraw[]|select((.before.wall_ns|add)>(.after.wall_ns|add))]|length),
      instruction_wins:([$libraw[]|select((.before.instructions|add)>(.after.instructions|add))]|length)},
 table:{timing:false,slot_bytes:16,unit:"allocated slot bytes",field:"ExprNode.d u32le",
      rows:[$large[]|stats],wtn_sums:($quick|wtn_table),corpus:$corpus},
 checks:$cases,verify:["make","-s","-f","bench/span/Makefile","verify-span"]}
end
