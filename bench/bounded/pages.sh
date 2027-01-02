#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/bounded
tmp=$(mktemp -d .build/bounded/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "$p/summary.sh" | cmp - "$p/summary.json"
jq -sce '
    . as [$s,$e,$a,$l,$p] |
    [{id:"bounded",body:{next:[]}},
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
     {id:"bounded-build",body:{verify:$s.build,measure:["make","-f","bench/bounded/Makefile","bounded-sample"],
       dist:["make","-f","bench/bounded/Makefile","bounded-dist"],exe:[$e.baseline,$e.candidate],
       suite:"bench/bounded/BoundedTest.lean",mutations:"bench/bounded/test.json",official_comparison:"frontier-arena"}}] |
    .[0].body.next=map(.id)[1:] |
    if any(.[];.body|tojson|utf8bytelength>1024) then error("page_limit") else . end' \
    "$p"/{summary,effect,test,library,pairs}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn bounded_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["bounded"]}"#,' '    }' '}'
