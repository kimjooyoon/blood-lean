#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/frontier
tmp=$(mktemp -d .build/frontier/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "$p/summary.sh" > "$tmp/summary"
cmp "$tmp/summary" "$p/summary.json"
jq -sce --rawfile table "$p/peers.tsv" --rawfile history "$p/history.tsv" --rawfile cpu "$p/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$p"/{linux,labels,target,peak,rates}.json > "$tmp/peers"
jq -sce -f bench/frontier/arena.jq "$tmp/peers" "$p"/{sources,gap,job}.json > "$tmp/arena"
bash bench/retention/summary.sh | cmp - bench/retention/summary.json
jq -sce -f bench/retention/pages.jq bench/retention/{summary,report,dispatch}.json > "$tmp/retention"
bash bench/shared/report.sh | cmp - bench/shared/report.json
jq -ce -f bench/shared/pages.jq bench/shared/report.json > "$tmp/shared"
jq -sce --slurpfile peers "$tmp/arena" --slurpfile retention "$tmp/retention" --slurpfile shared "$tmp/shared" '
    . as [$s,$m,$c,$a,$p,$lib,$b,$x,$k,$h] |
    ($s|{official,order,platform,mac,wtn,mathlib}) as $speed |
    [{id:"frontier",body:{next:[]}},
     {id:"frontier-status",body:{
        official:$s.official,order:$s.order,mac:$s.mac,wtn:($s.wtn|{decls,roots,ns,vs_lean,wins,pairs,met}),
        mathlib:$s.mathlib,synthetic:$a.synthetic,tests:$s.audit.runs,worker_share:($s.declaration_share|map(.share))}},
     {id:"frontier-speed",body:$speed},
     {id:"frontier-rule",body:{
        model:"bench/frontier/Frontier.lean",code:"bench/frontier/resume.patch",
        guards:["prepared workers joined","inductives valid","recursors valid","depth exhausted","same environment"],
        cut:"minimum failed declaration",reuse:"[0,cut)",deep:"[cut,n)",other_start:0,
        initial_steps:[150000,16384],on_fuel:"careful",on_careful_depth:"deep",on_direct_depth:"patient",
        changed_equality_rules:false}},
     {id:"frontier-audit",body:$a},
     {id:"frontier-clock",body:$c},
     {id:"frontier-bounds",body:$b},
     {id:"frontier-attempts",body:$x},
     {id:"frontier-pairs",body:$p},
     {id:"frontier-bands",body:$k},
     {id:"frontier-bins",body:$h},
     {id:"frontier-mathlib",body:$lib},
     {id:"frontier-branch",body:{accepted:$m.branch,rejected:$m.rejected_input,order:$s.order,
        inputs:["perf/ite-taken-branch","perf/ite-taken-branch-bad"]}},
     {id:"frontier-build",body:{verify:$s.build,test:["make","-f","bench/frontier/Makefile","frontier-check"],
        measure:["make","-f","bench/frontier/Makefile","frontier-sample"],exe:[$m.baseline,$m.candidate]}}] |
    [.[0],$peers[0][0]]+.[1:]+$retention[0]+$shared[0]+$peers[0][1:] |
    .[0].body.next=map(.id)[1:] |
    if any(.[];.body|tojson|utf8bytelength>1024) then error("page_limit") else . end' \
    "$p"/{summary,effect,timing,audit,pairs,library,bounds,attempts,bands,bins}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn frontier_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["frontier"]}"#,' '    }' '}'
