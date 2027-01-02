#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/frontier
tmp=$(mktemp -d .build/frontier/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "$p/summary.sh" > "$tmp/summary"
cmp "$tmp/summary" "$p/summary.json"
jq -sce '
    . as [$s,$m,$c,$a,$p,$lib] |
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
     {id:"frontier-pairs",body:$p},
     {id:"frontier-mathlib",body:$lib},
     {id:"frontier-branch",body:{accepted:$m.branch,rejected:$m.rejected_input,order:$s.order,
        inputs:["perf/ite-taken-branch","perf/ite-taken-branch-bad"]}},
     {id:"frontier-build",body:{verify:$s.build,test:["make","-f","bench/frontier/Makefile","frontier-check"],
        measure:["make","-f","bench/frontier/Makefile","frontier-sample"],exe:[$m.baseline,$m.candidate]}}] |
    .[0].body.next=map(.id)[1:] |
    if any(.[];.body|tojson|utf8bytelength>1024) then error("page_limit") else . end' \
    "$p"/{summary,effect,timing,audit,pairs,library}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn frontier_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["frontier"]}"#,' '    }' '}'
