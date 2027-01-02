#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/route
out=.build/route
tmp=$(mktemp -d "$out/pages.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bash "$src/verify.sh"
jq -sce --rawfile first "$src/ci.tsv" --rawfile second "$src/second.tsv" '
    def rows: split("\n")|.[1:]|map(select(length>0)|split("\t"));
    def size: tojson|utf8bytelength+1;
    . as [$s,$a,$t,$k,$b,$r] |
    ($s|del(.audit,.accept,.reject,.make)) as $speed |
    [{id:"route-speed",body:$speed},
     {id:"route-classes",body:($s|{order,batches,accept,reject})},
     {id:"route-checks",body:{scope:"serial",cases:[$a.cases[]|[.name,.shadow.fired,.shadow.compared,.shadow.split]],
        audit:$s.audit,controls:$t.cases,proof:"bench/route/Selector.lean",scope_proof:"field_lookup_and_budget",full_equivalence:false}},
     {id:"route-focus",body:{order:$s.order,source:$b.run,cols:["file","ns0","ns1","instructions0","instructions1","rss0","rss1"],
        batches:([$first,$second]|map(rows|map(select(.[0] as $n|$b.instructions.selected|map(.name)|index($n))|
            [.[0],([.[2],.[3],.[5],.[6],.[8],.[9]]|map(tonumber)[])])))}},
     {id:"route-build",body:{compiler:$k.compiler,cpu:$k.computer,profile:[$k.control,$k.candidate],
        input:$k.patch,previous:$r.candidate,make:["route-check","route-audit","route-coverage","route-stream","route-dist"]}},
     {id:"route-cost",body:{query:"route-speed",cli_bytes:($speed|size),calls:1,wire:"bench/route/wire.json",metric:"utf8"}}] |
    if any(.[];.body|size>=1024) or $r.candidate[:12]!="d594a7b643e9" or
        any(.[3].body.batches[];length!=($b.instructions.selected|length)) then error("route_pages")
    else [{id:"route",body:{v:1,profile:"route",official:false,next:map(.id)}}]+. end' \
    "$src/summary.json" "$src/audit.json" "$src/test.json" "$src/ci.json" bench/apart/target.json bench/apart/linux.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn route_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["route"]}"#,' '    }' '}'
