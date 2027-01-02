#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/congruent
tmp=$(mktemp -d .build/congruent/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "$p/summary.sh" > "$tmp/summary"
cmp "$tmp/summary" "$p/summary.json"
jq -sce '
    . as [$s,$a,$c,$w,$pair,$lib,$test,$count,$j,$l,$t,$pk,$g,$om,$rates] |
    ($s|{official,order,platform}) as $label |
    ($a.rows|map(select(.[6]>0))) as $hits |
    ($hits|INDEX(.[1])) as $audit |
    ($rates.rows|INDEX(.name)) as $cost |
    ($l.cases|map(select($audit[.sha256]!=null))) as $shared |
    ($l.cases|map(select($audit[.sha256]==null))) as $other |
    def four: (. * 10000|round)/10000;
    def totals: {n:length,cpu_ns:[(map($cost[.name].cpu_ns[0])|add),(map($cost[.name].cpu_ns[1])|add)],
        wall_ns:[(map(.old_ns)|add),(map(.new_ns)|add)],
        instructions:[(map(.before)|add),(map(.after)|add)]};
    if $l.runs!=$j.runs or $l.runs!=$om.runs or $t.run!=$l.runs[1] or $t.run!=$g.run or $pk.run!=$t.run or
        $l.stage!="pull_request" or $l.mathlib!=false or $t.published_rank!=false or $g.published_rank!=false or
        $l.matched!=$j.after.n or $l.matched!=$t.cases or $l.matched!=$g.matched or $t.complete!=$pk.complete or
        $l.wall_x!=$j.wall_x or $l.instructions_x!=$j.work_x or $l.rss_new_over_old!=$j.rss_ratio or
        $l.correct[1]!=$j.labeled or $l.declined[1]!=0 or $l.correct[1]!=$t.labels or
        $t.instructions.total!=$j.after.instructions or $t.wall_ns.total!=$j.after.ns or $pk.peak_bytes!=$j.after.peak or
        $g.wall_ns!=[$j.after.ns,$t.wall_ns.best] or $g.order[1]!=$t.wall_ns.peer or
        ($shared|map(.sha256)|sort)!=($hits|map(.[1])|sort) or ($l.cases|length)!=$l.matched or
        $rates.runs!=$l.runs or ($cost|keys)!=($l.cases|map(.name)|sort) or
        ($l.cases|totals)!={n:$l.matched,cpu_ns:[$j.before.cpu_ns,$j.after.cpu_ns],wall_ns:[$j.before.ns,$j.after.ns],instructions:[$j.before.instructions,$j.after.instructions]} or
        $count.timing!=false or $count.wtn.decls!=$s.wtn.decls or $count.wtn.comparison>$count.wtn.ticks or
        $a.hits!=$a.replayed or $a.n!=54 or $pair.all.wins!=$s.wtn.wins then error("scope") else
    [{id:"congruent",body:{next:[]}},
     {id:"congruent-arena",body:{
        stage:$l.stage,published_rank:$t.published_rank,mathlib:$l.mathlib,runs:$l.runs,rev:$l.candidate[:12],
        correct:$l.correct[1],labels:$j.labeled,matched:$l.matched,candidates:$t.candidates,eligible:$t.complete,
        positions:{instructions:$t.instructions.position,wall:$t.wall_ns.position,peak:$pk.position},
        cpu_ns:[$j.before.cpu_ns,$j.after.cpu_ns],
        wall_ns:[$j.before.ns,$j.after.ns],instructions:[$j.before.instructions,$j.after.instructions],
        peak_bytes:[$j.before.peak,$j.after.peak],wins:$om.wall_ns.wins,
        wall_x:($j.wall_x|four),work_x:($j.work_x|four),rss_new_over_old:($j.rss_ratio|four),
        peer:$g.order[1],same_run:$g.same_run,need_ns:$g.must_save_ns}},
     {id:"congruent-split",body:{runs:$l.runs,mathlib:$l.mathlib,group_by:"local serial replay hits by sha256",causal:false,
        columns:["input","local_hits","old_ns","new_ns","old_instructions","new_instructions","old_bytes","new_bytes"],
        rows:[$shared[]|[.name,$audit[.sha256][6],.old_ns,.new_ns,.before,.after,.old_rss,.new_rss]],
        with_hits:($shared|totals),others:($other|totals)}},
     {id:"congruent-gap",body:($g|del(.top)+{columns:["input","gap_ns","ours_ns","peer_ns"],
        rows:[.top[:3][]|[.name,.gap_ns,.wall_ns[]]]})},
     {id:"congruent-wtn-steps",body:($count|{scope,timing,repeats,unit:"Hc.step_on",comparison:.first,wtn,
        columns:["decl","ticks","ticks_in_compare"],rows:[.rows[:2][]|.top[:2][]|[.decl,.ticks,.counters[0]]],
        verify:["make","-f","bench/congruent/Makefile","congruent-counters"]})},
     {id:"congruent-result",body:($label+{
        mac:{n:$s.mac.n,ns:$s.mac.ns,other50:$s.remainder,peak:$s.mac.rss},
        wtn:($s.wtn|{decls,roots,vs_lean,vs_fields:.x,ns,wins,pairs,met}),
        mathlib:{n:$s.mathlib.n,ns:$s.mathlib.ns},
        checks:[$a.n,$a.hits,$a.replayed]})},
     {id:"congruent-speed",body:($label+($s|{mac,wtn,mathlib,mathlib_in_mac}))},
     {id:"congruent-case",body:($label+$s.bottleneck+{unit:$s.unit})},
     {id:"congruent-remainder",body:($label+{omit:$s.bottleneck.name,n:50,ns:$s.remainder,also_omit:"magma-list-pair-n7",other49:$s.other49})},
     {id:"congruent-outcomes",body:($label+$s.outcome)},
     {id:"congruent-wtn",body:($label+$s.wtn+{per_visit:$pair.per_visit,quantiles_ppm:$pair.all.ratio_ppm,
        includes:["kernel","roots"],excludes:["load","identity","cache"]})},
     {id:"congruent-library",body:$lib},
     {id:"congruent-replay",body:($s.replay+{agreement:"node id",distinct_types:($a.rows|map(.[8])|add),
        distinct_terms:($a.rows|map(.[9])|add),exhausted:($a.rows|map(.[5])|add),test:$test.audit})},
     {id:"congruent-build",body:{verify:$s.build,test:["make","-f","bench/congruent/Makefile","congruent-check"],
        trial:["make","-f","bench/congruent/Makefile","congruent-sample"],exe:[$c.control,$c.candidate]}},
     {id:"congruent-rule",body:{scope:"one attempt",requires:["closed","same head","two arguments","Pi","application","type equality","term equality","Bool constructor"],
        min_nodes:1024,max_steps:256,miss_limit:2,fallback:"whnf",model:"bench/congruent/Congruence.lean",code:"bench/congruent/judgment.blood",
        research:"https://adam.chlipala.net/papers/EnginePOPL27/"}}
    ] + [$w.rows[]|{id:("congruent-work-"+(.name|ascii_downcase)),body:(.+{unit:$w.unit,order:$w.order})}] |
    (INDEX(.id)) as $index |
    {id:"congruent-status",body:{
        pr:($index["congruent-arena"].body|{runs,mathlib,published_rank,correct,labels,matched,eligible,positions,wall_x,work_x,rss_new_over_old}),
        no_local_hits:($other|totals|{n,wall_ns}),
        wtn_local:($s.wtn|{decls,roots,vs_lean,vs_fields:.x,met}+($count.wtn|{ticks,comparison}))}} as $status |
    if ($status.body|tojson|utf8bytelength)>512 then error("status_limit") else [.[0],$status]+.[1:] end |
    .[0].body.next=map(.id)[1:] |
    if any(.[];.body|tojson|utf8bytelength>1024) then error("page_limit") else . end end' "$p"/{summary,replay,ci,weights,pairs,library,test,counters,job,linux,target,peak,gap,omission,rates}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn congruent_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["congruent"]}"#,' '    }' '}'
