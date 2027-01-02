#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/congruent
tmp=$(mktemp -d .build/congruent/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "$p/summary.sh" > "$tmp/summary"
cmp "$tmp/summary" "$p/summary.json"
jq -sce '
    . as [$s,$a,$c,$w,$pair,$lib,$test] |
    ($s|{official,order,platform}) as $label |
    if $a.hits!=$a.replayed or $a.n!=54 or $pair.all.wins!=$s.wtn.wins then error("scope") else
    [{id:"congruent",body:{next:[]}},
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
    .[0].body.next=map(.id)[1:] end' "$p"/{summary,replay,ci,weights,pairs,library,test}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn congruent_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["congruent"]}"#,' '    }' '}'
