#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/route
out=.build/route
tmp=$(mktemp -d "$out/pages.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bash "$src/verify.sh"
.build/round/compare mathlib-summary route "$src/mathlib.json" > "$tmp/summary"
for module in Chain Budget; do
    "$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" "$module"
done > "$tmp/wtn"
jq -sce --slurpfile pools "$tmp/wtn" --slurpfile snapshots "$src/kernel.json" --slurpfile repeat "$src/repeat.json" \
    --slurpfile library "$src/mathlib.json" --slurpfile summary "$tmp/summary" \
    --rawfile first "$src/ci.tsv" --rawfile second "$src/second.tsv" '
    def rows: split("\n")|.[1:]|map(select(length>0)|split("\t"));
    def size: tojson|utf8bytelength+1;
    . as [$s,$a,$t,$k,$b,$r] |
    ($s|del(.audit,.accept,.reject,.make)) as $speed |
    ($snapshots[0].visits+$repeat[0].visits) as $visits |
    ($pools|map(. as $p |
        ($a.cases|map(select(.name==$p.module))) as $cases |
        ($visits|map(select(.module==$p.module))) as $samples |
        if ($cases|length)!=1 or $p.decls!=$cases[0].declarations or
           ($samples|map(.tool)|unique)!=[0,1,2,3] or
           any($samples[];.export_sha256!=$cases[0].sha256 or .checked!=$p.decls or .roots!=$p.roots) or
           any([0,1,2,3][];. as $idx|([$samples[]|select(.tool==$idx)|.ns|length]|add)!=$p.runs)
        then error("wtn_scope") else
        {module,decls,roots,runs,ns:[.lean_ns,.apart_ns,.trial_ns],pairs,wins,
         paired:$cases[0].shadow.paired,four:$cases[0].shadow.four,sha256:$cases[0].sha256} end)) as $wtn |
    $library[0] as $lib |
    if $lib.baseline!=$k.control or $lib.candidate!=$k.candidate or $lib.cpu!=$k.computer
       then error("mathlib_scope") else . end |
    if ($wtn|map(.runs)|add)!=$s.wtn.runs or
       [range(3) as $i|$wtn|map(.ns[$i])|add]!=([$s.wtn.lean_ns]+$s.wtn.ns)
    then error("wtn_totals") else . end |
    [{id:"route-speed",body:$speed},
     {id:"route-classes",body:($s|{order,batches,accept,reject})},
     {id:"route-checks",body:{scope:"serial",cases:[$a.cases[]|[.name,.shadow.fired,.shadow.compared,.shadow.split]],
        audit:$s.audit,controls:$t.cases,proof:"bench/route/Selector.lean",scope_proof:["field_index","bounded_nested_selection","step_reserve"],full_equivalence:false}},
     {id:"route-focus",body:{order:$s.order,source:$b.run,cols:["file","ns0","ns1","instructions0","instructions1","rss0","rss1"],
        batches:([$first,$second]|map(rows|map(select(.[0] as $n|$b.instructions.selected|map(.name)|index($n))|
            [.[0],([.[2],.[3],.[5],.[6],.[8],.[9]]|map(tonumber)[])])))}},
     {id:"route-build",body:{compiler:$k.compiler,cpu:$k.computer,profile:[$k.control,$k.candidate],
        input:$k.patch,previous:$r.candidate,make:["route-check","route-audit","route-coverage","route-stream","route-mathlib","route-dist"]}},
     {id:"route-cost",body:{query:"route-speed",cli_bytes:($speed|size),calls:1,wire:"bench/route/wire.json",metric:"utf8"}},
     {id:"route-wtn",body:{scope:"kernel_and_roots",order:["lean","apart","route"],verdict_cache:false,
        counts:"serial_audit",modules:$wtn}},
     {id:"route-mathlib",body:($summary[0]+{scope:"macos_fifo",cpu:$lib.cpu,sha256:$lib.sha256,order:$lib.order,
        profiles:[$lib.before.checker,$lib.after.checker],wall_ns:[$lib.before.wall_ns,$lib.after.wall_ns],
        instructions:[$lib.before.instructions,$lib.after.instructions],footprint_by_trial:$lib.peak_footprint,
        strictly_lower_all_pairs:(["wall_ns","instructions","max_rss"]|map(. as $field|
          {key:$field,value:(($lib.after[$field]|max)<($lib.before[$field]|min))})|from_entries)})}] |
    if any(.[];.body|size>=1024) or $r.candidate[:12]!="d594a7b643e9" or
        any(.[3].body.batches[];length!=($b.instructions.selected|length)) then error("route_pages")
    else [{id:"route",body:{v:1,profile:"route",official:false,next:map(.id)}}]+. end' \
    "$src/summary.json" "$src/audit.json" "$src/test.json" "$src/ci.json" bench/apart/target.json bench/apart/linux.json > "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src/linux.json" "$src/labels.json" "$src/target.json" "$src/peak.json" "$src/rates.json" > "$tmp/linux"
reference=$(jq -er '.candidate[:12]' bench/round/ci.json)
jq -sce --rawfile history "$src/history.tsv" --arg reference "$reference" -f bench/route/score.jq \
    "$tmp/index" "$tmp/linux" "$src/linux.json" > "$tmp/combined"
bash bench/lens/verify.sh
jq -sce -f bench/lens/pages.jq "$tmp/combined" bench/lens/{summary,wtn,mathlib,wire}.json > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn route_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["route"]}"#,' '    }' '}'
