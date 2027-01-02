#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/bounded
tmp=$(mktemp -d .build/bounded/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "$p/summary.sh" | cmp - "$p/summary.json"
bash "$p/public.sh" | cmp - "$p/public.json"
jq -sce --rawfile table "$p/peers.tsv" --rawfile history "$p/history.tsv" --rawfile cpu "$p/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$p"/{linux,labels,target,peak,rates}.json > "$tmp/peers"
jq -sce -f bench/frontier/arena.jq "$tmp/peers" "$p"/{sources,gap,job}.json > "$tmp/arena"
jq -sce -f bench/scatter/pages.jq bench/scatter/{summary,hot,report,proof,joint}.json > "$tmp/scatter"
jq -ce -f bench/span/pages.jq bench/span/summary.json > "$tmp/span"
jq -ce -f bench/horner/pages.jq bench/horner/summary.json > "$tmp/horner"
jq -sce --slurpfile horner "$tmp/horner" --slurpfile arena "$tmp/arena" --slurpfile scatter "$tmp/scatter" --slurpfile span "$tmp/span" '
    def prefix: sub("^frontier-";"bounded-");
    def metric: {wins,losses,ties,faster,min_omissions:(.remove|length),first:.remove[0],without_largest};
    def cut: {batches,wall_ns:(.wall_ns|metric),instructions:(.instructions|metric)};
    ($arena[0]|map(.id|=prefix | if .body.next then
        .body.next|=(if type=="array" then map(prefix) else prefix end) else . end)) as $peers |
    . as [$s,$e,$a,$l,$p,$tr,$k,$b,$pl,$public,$streams,$labels] |
    $peers[0].body as $linux |
    ($tr.since695 | . as $z | (cut + {scope:"pull_request",published_rank:false,mathlib:false,
        runs,versions,identical,matched,peak_bytes,wall_x:(.wall_ns.before/.wall_ns.after),
        instructions_x:(.instructions.before/.instructions.after),rss_ratio:(.peak_bytes[1]/.peak_bytes[0])}) |
        .wall_ns += ($z.wall_ns|{before,after}) | .instructions += ($z.instructions|{before,after})) as $since |
    {mac:($tr.mac|cut),linux:($tr.linux|cut)} as $cuts |
    [{id:"bounded",body:{next:[]}},
     {id:"bounded-delta",body:{
       versions:$linux.versions,order:$s.order,scope:$linux.scope,published_rank:$linux.published_rank,
       runs:$linux.runs,correct:$linux.correct,matched:$linux.matched,unit:"ns",wall:$linux.wall_ns,cpu:$linux.cpu_ns,
       instructions:$linux.instructions,peak_bytes:$linux.peak_bytes,position:$linux.positions,
       mac_wall:$s.mac.ns,mac_mathlib:$s.mathlib.ns,wtn_kernel_roots:$s.wtn.ns,vs_lean:$s.wtn.vs_lean,
       min_omissions_wall:{linux:$cuts.linux.wall_ns.min_omissions,mac:$cuts.mac.wall_ns.min_omissions},
       eligible:$linux.complete,fresh:$linux.fresh_complete,pr_mathlib:false,
       since_695:($since|{rev:.versions[0],run:.runs[0],wall_ns:.wall_ns.before,instructions:.instructions.before,
           peak_bytes:.peak_bytes[0],wall_wins:.wall_ns.wins}),
       next:["bounded-arena","bounded-speed","bounded-trim","bounded-since"]}},
     $peers[0],
     {id:"bounded-since",body:$since},
     {id:"bounded-public",body:$public},
     {id:"bounded-coverage",body:{
        arena:$labels,semantic_equivalence_proved:false,local:$s.local,
        streamed:($streams|{official,arena,bytes,largest,accepted:[.cases[]|select(.exit==0)|.name]}),
        rerun:["make","-f","bench/bounded/Makefile","bounded-stream"],
        next:["bounded-audit","bounded-rule","bounded-arena"]}},
     {id:"bounded-status",body:{
       official:$s.official,order:$s.order,mac:$s.mac,wtn:($s.wtn|{ns,vs_lean,decls,roots,wins,pairs,met}),
       mathlib:($l|{samples_per_binary,mean_wall_ns,max_rss}),local:$s.local,
       mutations:($a|{accepted,rejected}),stopped:$a.fixture.stopped}},
     {id:"bounded-speed",body:($s|{official,order,platform,mac,wtn,mathlib,local})},
     {id:"bounded-rule",body:{proof:"bench/bounded/Bound.lean",code:"bench/bounded/probe.patch",
       regular:"same ranked definitions",grant:"min(64,steps/2)",nested:"same grant",charge:"spent",
       match:"equal",different:"continue reduction",stop:"continue reduction",negative_cache:false,
       careful:8192,ordered_retry_initial_steps:16384,deep_initial_steps:150000,argument_type_checks:true,
       hypotheses:["sound positive comparison","correct subsequent reduction"],
       verify:$s.build,detail:["frontier-rule","frontier-sharing","frontier-projection"]}},
     {id:"bounded-audit",body:($a|del(.cases)+{modules:["Chain","Budget"],instrumented:true})},
     {id:"bounded-inputs",body:($e|{discarded,fold,tree,bad})},
     {id:"bounded-pairs",body:$p},
     {id:"bounded-mathlib",body:$l},
     {id:"bounded-trim",body:{scope:"sum over 51 same inputs, no Mathlib",unit:"sum of batch medians",
       min_omissions:"fewest removals erasing the faster side’s strict lead",
       first:"largest contribution to the lead",proof:"bench/bounded/Trim.lean",
       mac:$cuts.mac,linux:$cuts.linux}},
     {id:"bounded-bands",body:$k},
     {id:"bounded-bins",body:$b},
     {id:"bounded-platform",body:($pl|del(.improved_work,.regressed_work))},
     {id:"bounded-build",body:{verify:$s.build,measure:["make","-f","bench/bounded/Makefile","bounded-sample"],
       dist:["make","-f","bench/bounded/Makefile","bounded-dist"],exe:[$e.baseline,$e.candidate],
       suite:"bench/bounded/BoundedTest.lean",mutations:"bench/bounded/test.json",official_comparison:"bounded-arena"}}] + $horner[0] + $span[0] + $scatter[0] + $peers[1:] |
    .[0].body.next=map(.id)[1:] |
    if any(.[];.body|tojson|utf8bytelength>1024) then error("page_limit") else . end' \
    "$p"/{summary,effect,test,library,pairs,trim,bands,bins,platform,public,stream,labels}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn bounded_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["bounded"]}"#,' '    }' '}'
