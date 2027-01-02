#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p .build/fold
tmp=$(mktemp -d .build/fold/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
for spec in speed=linux/speed cost=linux/speed-cost impact=linux/impact verdicts=labels \
    time=limit/wall_ns instructions=limit/instructions memory=limit/peak_bytes \
    wtn=wtn pairs=paired phases=phases budget=budget checks=checks mathlib=mathlib pipe=pipe; do
    key=${spec#*=}
    make -s -f bench/fold/Makefile fold-node KEY="$key" > "$tmp/page"
    jq -ce --arg id "fold-${spec%=*}" --arg key "$key" \
        'if (type=="object" or type=="array") and (tojson|length)<=1024 and (tojson|contains("#")|not)
         then {id:$id,key:$key,body:.} else error("page") end' "$tmp/page" >> "$tmp/pages"
done
jq -sce --slurpfile src bench/fold/graph.json '
    ($src[0].nodes.linux) as $run |
    [{id:"fold",key:"root",body:{v:1,profile:"fold",stage:$run.stage,published_rank:false,
        candidate:$run.candidate,run:$run.run,mathlib_in_pr:false,next:map(.id)}}]+.' "$tmp/pages" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn fold_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["fold"]}"#,' '    }' '}'
