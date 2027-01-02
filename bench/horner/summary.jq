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
. as [$a,$b,$w,$p,$lib,$both,$r,$proof,$cases,$timing] |
[$a.visits[],$b.visits[]] as $rows |
if ($a|del(.visits))!=($b|del(.visits)) or $a.visits==$b.visits or
    any($a,$b;valid($timing.rows)|not) or
    $a.revisions[-1]!="c31f193bb9c620cdf50414f5c44331371f4748af" or
    $w.decls!=3525 or $w.roots!=24 or $w.runs!=224 or $w.pairs!=32 or $p.all.wins!=$w.wins or
    $p.order!=["bounded","horner"] or $lib.order!=$p.order or
    $lib.samples_per_binary!=6 or $lib.mean_wall_ns!=$both.abba_ns or $lib.order!=$both.order or
    $both.official or $both.n!=12 or $both.batches!=6 or
    ($proof.roots|unique|length)!=8 or $proof.rejected!={"kernel-ref":8,horner:8} or
    $r.order!=$p.order or $r.reverse_mismatch!=0 or $r.workers!=8 or
    $r.decls!=($w.decls*8) or $r.per_worker.rows!=128 or ($r.per_worker.equal|not) or
    $r.forced.replayed!=$r.forced.inserted or $r.small<=$r.inferred or
    $cases.cases!=82 or $cases.golden!=2330
then error("horner_scope") else
{official:false,submitted:false,order:$p.order,platform:[$a.cpu,$a.os,$a.compiler],
 change:"application interning",model:"Horner over BitVec 64",
 proof:{source:"bench/horner/Horner.lean",roots:($proof.roots|length),rejected:$proof.rejected,interfaces:$proof.interfaces},
 wtn:{workers:8,decls:$w.decls,roots:$w.roots,runs:$w.runs,wins:$w.wins,pairs:$w.pairs,
      lean_ns:$w.lean_ns,ns:[$w.bounded_ns,$w.trial_ns],x:$w.vs_bounded,vs_lean:$w.vsLean,
      paired_ppm:$p.all.ratio_ppm,peak_process_bytes:bytool($rows;map(.peak_rss)|max),
      goal:$w.goal_x,met:$w.meets_target,parse:false,cache:false,identity:false},
 separate:{load_ns:stage($rows;"load_ns"),identity_ns:stage($rows;"identity_ns")},
 mathlib:($both|del(.order,.official)),
 trace:($r|{runs,workers,decls,roots,small,insertions,long_path,inferred,inferred_words,
      reverse_mismatch,per_worker:(.per_worker|{rows,equal}),forced,extra:(.probes|map(.total)),timing}),
 checks:$cases,verify:["make","-s","-f","bench/horner/Makefile","verify-horner"]}
end
