def work: [.decls,.nodes,.evaluated,.inferred,.spines,.probes,.inserted,.clears,.fallback];
def line: [.workers,.checked_ns,.load_ns,.identity_ns,.process_instructions,.footprint,.rss];
def rounded: .*10000|round/10000;
. as [$old,$s,$wtn,$library,$wire] |
($wtn+$library) as $all |
$s.total[3] as $base | $s.total[4] as $next |
($wire.root.request+$wire.root.reply) as $single |
($wire.module.request+$wire.module.reply) as $batch |
if $s.total[3].workers!=8 or $s.total[4].workers!=10 or $wire.root.calls!=($s.modules|map(.roots)|add) or
    $wire.module.calls!=2 or $wire.roots.calls!=2 or $wire.identical_roots!=true or
    any($wire.inputs[];.controls!=18) then error("scope") else
($old+[
    {id:"route-lens",body:{official:false,cpu:$s.cpu,scope:"WTN kernel + roots",verdict_cache:false,
        metric:"sum of per-input medians",inputs:($s.modules|map(.module)),roots:$wire.root.calls,
        runs_per_input:$s.runs_per_module,lean_runs_per_input:$s.lean_runs_per_module,
        workers:[8,10],lean_ns:$base.lean_ns,ns:[$base.checked_ns,$next.checked_ns],
        vs_8_workers:($base.checked_ns/$next.checked_ns|rounded),vs_lean:$next.vs_lean,goal_x:$s.goal_x,met:$s.achieved,
        process_instructions_ratio:($next.process_instructions/$base.process_instructions|rounded),
        peak_ratio:($next.footprint/$base.footprint|rounded),
        mcp:{task:"WTN lookup",calls:[$wire.root.calls,$wire.module.calls],utf8:[$single,$batch],handshake:false,discovery:false},
        next:["route-pool","route-ops","route-reads","route-replay","route-score"]}},
    {id:"route-pool",body:{scope:"WTN",cpu:$s.cpu,checker:"route lab",official:false,
        cols:["workers","kernel_roots_ns","load_ns","identity_ns","process_instructions","footprint","rss"],
        process_reps:7,memory:"max bytes",ns:"sum of medians",rows:($s.total|map(line)),
        checked_ns_by_batch:$s.per_batch,fastest:$s.fastest,
        agent_dispatch:{min_decls:1024,expressions:[65536,131071],workers:10,arena:false},
        make:["-f","bench/lens/Makefile","lens-clock"]}},
    {id:"route-ops",body:{scope:"kernel",scheduler:"fixed ranges",time:false,official:false,repeat:2,
        cols:["decls","nodes","eval_app","infer_app","spines","probes","inserted","clears","fallback"],
        inputs:($all|map({name:.module,workers:8,values:(.results[-1]|work),
            nodes_by_workers_2_4_6_8:(.results|map(.nodes))})),
        make:["-f","bench/lens/Makefile","lens-wtn","lens-mathlib"]}},
    {id:"route-reads",body:{scope:"find_read",scheduler:"fixed ranges",workers:8,
        selected_variables_max:$all[0].results[-1].support_max,cols:$all[0].results[-1].states,
        inputs:($all|map({name:.module,rows:.results[-1].reads}))}},
    {id:"route-replay",body:($wire+{next:["replay","route-lens"]})}
]) | .[0].body.next=map(.id)[1:] |
if any(.[];.body|tojson|utf8bytelength>=1024) then error("lens_bytes") else . end end
