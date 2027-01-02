def nat: type=="number" and .>=0 and .==floor and .<4294967296;
def vec($n): length==$n and all(.[];nat);
def cols(f): map(f)|transpose|map(add);
def row($pin;$owned):
    . as $r |
    .workers==8 and .decls==$pin.decls and .decls==$owned.decls and .resets==$owned.resets and .skipped==0 and
    (.contexts|vec(24)) and (.totals|vec(14)) and (.peak|vec(14)) and
    (.observed|vec(16)) and (.local|vec(16)) and (.global|vec(16)) and
    all(range(14);. as $i|$r.peak[$i]<=$r.totals[$i] and $r.peak[$i]*8>=$r.totals[$i]) and
    all(range(16);. as $i|$r.global[$i]<=$r.local[$i] and $r.local[$i]<=$r.observed[$i] and
        $r.local[$i]<=$r.global[$i]*8) and
    all(range(4);. as $i|($r.observed[4*$i:4*$i+4]|add)==$r.totals[10+$i]) and
    all([0,1][];. as $op|($op*12) as $j |
        ($r.contexts[$j:$j+12]|add)==$r.totals[10+$op] and
        $r.contexts[$j]+$r.contexts[$j+6]==($r.local[4*$op:4*$op+4]|add)) and
    .contexts[2]==0 and .contexts[8]==0 and
    (.points|length)==(.points|unique_by(.id)|length) and
    all(.points[]; (.id|nat) and .id<$pin.decls and (.name|length)>0 and (.calls|vec(14)) and
        (.calls[0]>=2000 or .calls[1]>1) and (.calls as $v|all(range(14);. as $i|$v[$i]<=$r.peak[$i]))) and
    all(.heads[]; (.name|length)>0 and (.evals|nat) and (.infers|nat) and .evals+.infers>400);
def groups: [.[0:6],.[6:12],.[12:18],.[18:24]];
def partition:
    (cols(.contexts)|groups) as $g |
    ($g|transpose|map(add)) as $a |
    {calls:($a|add),distinct_worker:$a[0],syntactic_repeats:($a[1:]|add),
     reset:$a[1],mode:$a[2],universe:$a[3],values:$a[4],projected_repeats:$a[5]};
def leaders:
    [.[].heads[]|select(.name!="_")]|group_by(.name)|map(select(length==8)|
        [.[0].name,(map(.evals)|add),(map(.infers)|add)])|sort_by(-.[1],.[0])[:6];
def steps:
    [.[].points[]]|group_by(.id)|map(select(length==8)|
        [.[0].name,(map(.calls[0])|add),(map(.calls[1])|add),(map(.calls[2])|add),(map(.calls[3])|add)])|
        sort_by(-.[1],.[0])[:5];
. as [$pins,$owned,$a,$b] |
[$a,$b] as $runs |
if ($pins.rows|map(.module))!=["Chain","Budget"] or ($owned|length)!=128 or ($a|length)!=8 or ($b|length)!=8 or
   any(range(16);. as $i | ($i/8|floor) as $k |
       $runs[$k][$i%8] | row($pins.rows[$k];$owned[4*($i+8*$k)])|not)
then error("projection_scope") else
($runs|add) as $all |
{instrumented:true,profile:"frontier",roots:false,timing:false,workers:8,runs:16,
 decls:($all|map(.decls)|add),resets:($all|map(.resets)|add),summary:($all|partition),
 rows:["eval_uncached","eval_eligible","infer","infer_value"],
 columns:["first","reset","mode","universe","values","repeat"],
 groups:($all|cols(.contexts)|groups),
 counters:["step_on","attempt","push_node","compare_new","eq_core","eq_proof","load","whnf_core_new","type_new","const_type","eval_app","application","atom_here","constant_pair"],
 modules:[range(2) as $k|$pins.rows[$k] as $pin|$runs[$k]|
    {module:$pin.module,sha256:$pin.sha256,decls:$pin.decls,
     summary:partition,totals:cols(.totals),max_worker:cols(.peak),steps:steps,heads:leaders,
     observed:cols(.observed),distinct_worker:cols(.local),distinct_module:cols(.global)}]}
end
