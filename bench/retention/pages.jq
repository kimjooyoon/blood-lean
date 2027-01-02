def numbers: [.types,.values,.retypes,.revalues,.repeats,.evictions,.evicted_types];
def feasible($choices;$n;$cap):
    reduce range($n) as $i ([range($cap+1)|1];
       . as $ways|[range($cap+1) as $b|[$choices[]|select(.<=$b)|$ways[$b-.]]|add//0])|.[$cap];
. as [$s,$r,$d] |
[{id:"frontier-retention",body:{
     order:$s.order,submitted:$s.submitted,fixed_repeats:$s.fixed.repeats,minimum:$s.fixed.bound,
     kernel_roots_ns:$s.wtn.ns,wins:$s.wtn.wins,pairs:$s.wtn.pairs,peak_process_bytes:$s.wtn.peak_process_bytes,
     performance_cases:$s.mac.matched,local_ns:$s.mac.ns,mathlib:false,
     observed:{samples:$d.captures,repeats:$d.repeats[:2],fills:$d.fills[:2],peak_wins:$d.wins.peak},
     next:["frontier-ownership","frontier-allocation","frontier-capacity","frontier-trial","frontier-replay"]}},
 {id:"frontier-ownership",body:$d},
 {id:"frontier-allocation",body:($s.fixed + {
     certificate:"bench/retention/Optimal.lean",scope:$r.scope,objective:$r.cost,table:"ManyEnt",slot_bytes:$r.slot_bytes,
     inputs:[$r.modules[].module],proof:"retention-proof",shared_policy:true,
     feasible:feasible($r.choices;$r.workers;$r.budget),constrained_by:"sum(scales)<=budget",price_unit:"repeats/unit"})},
 {id:"frontier-capacity",body:{
     scope:$r.scope,speed:false,columns:["types","values","retypes","revalues","repeats","evictions","evicted_types"],
     modules:[$r.modules[]|[.module,(.base|numbers),(.chosen|numbers)]],
     uniform_bytes:[$r.sweep[].bytes],uniform:[$r.sweep[].totals|numbers]}},
 {id:"frontier-trial",body:($s|{official,submitted,order,platform,wtn,mac,local})},
 {id:"frontier-replay",body:{
     verify:["make","-f","bench/retention/Makefile","verify-retention"],
     sample:["make","-f","bench/retention/Makefile","retention-sample"],
     measure:[".build/retention/count","--wtn"],production:"frontier",experimental:"bench/retention/split.patch",
     trace:"bench/retention/trace.patch",model:"bench/retention/certificate.jq",
     derived_from:"bench/retention/trace.json",worker_model:"fixed ranges, no work stealing",
     owners:["make","-f","bench/retention/Makefile","retention-owners"]}}]
