#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/nested
out=.build/nested
tmp=$(mktemp -d "$out/pages.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/measure" table "$src/ci.json" all > "$tmp/rows"
cmp "$tmp/rows" "$src/ci.tsv"
"$out/measure" table "$src/ci.json" total > "$tmp/all"
"$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" total > "$tmp/wtn"
"$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" all > "$tmp/modules"
jq -sce --rawfile data "$tmp/rows" --rawfile all "$tmp/all" --rawfile modules "$tmp/modules" \
    --rawfile raw "$src/ci.json" --rawfile first "$src/kernel.json" --rawfile second "$src/repeat.json" '
    def rows: split("\n")|.[1:]|map(select(length>0)|split("\t"));
    def pair($i): [.[ $i ],.[ $i+1 ]]|map(tonumber);
    def size: tojson|utf8bytelength+1;
    def round4: .*10000|round/10000;
    . as [$ci,$w,$a,$lib,$transport,$prior] |
    ($all|rows|.[0]) as $x |
    ($data|rows|map(select(.[1]=="1"))) as $rows |
    ($prior.instructions.selected|map(.name)) as $selected |
    {official:false,profiles:["burst","nested"],mac:{
        cases:($x[1]|tonumber),wall_ns:($x|pair(2)),x:($x[4]|tonumber|round4),
        instructions:($x|pair(5)),peak_rss:($x|pair(8))},
     wtn:{decls:$w.decls,roots:$w.roots,runs:$w.runs,
        ns:[$w.burst_ns,$w.trial_ns],lean_ns:$w.lean_ns,vs_lean:($w.vsLean|round4),x:($w.vs_burst|round4),
        goal_x:$w.goal_x,met:$w.meets_target}} as $speed |
    if $ci.scope!="ci" or $ci.candidate!=$lib.arena or $ci.control==$ci.candidate or
       $w.runs!=224 or $w.roots!=24 or $w.decls!=3525 or $w.goal_x!=10000 or
       $w.meets_target!=($w.trial_ns<=$w.max_ns) or $w.max_ns!=($w.lean_ns/$w.goal_x|floor) or
       ($rows|length)!=51 or $x[1]!="51" or ($a.cases|length)!=4 or $a.fired!=$a.compared or
       ($lib.cases|length)!=10 or any($lib.cases[];.exit!=0) or ($transport.cases|map(.exit))!=[0,0,1,1]
    then error("nested_evidence") else
    [{id:"nested-speed",body:$speed},
     {id:"nested-cases",body:{order:["burst","nested"],selected_by:$prior.run,
      rows:[$rows[] |select(.[0] as $k|$selected|index($k))|
        {name:.[0],ns:pair(2),x:(.[4]|tonumber|round4),instructions:pair(5),rss:pair(8)}]}},
     {id:"nested-wtn",body:{order:["lean","burst","nested"],unit:"ns",scope:"kernel+roots",reuse_verdict:false,pairs:$w.pairs,wins:$w.wins,
        rows:[$modules|rows[]|{name:.[0],decls:(.[1]|tonumber),roots:(.[2]|tonumber),runs:(.[3]|tonumber),
            ns:([.[4],.[6],.[7]]|map(tonumber))}],goal_ns:$w.max_ns,make:"nested-kernel"}},
     {id:"nested-checks",body:{serial:true,matched:$a.compared,nested:$a.nested,single:$a.single,
        inputs:[$a.cases[]|[.name,.shadow.nested,.shadow.single,.shadow.fallback]],
        stream:{count:($lib.cases|length),bytes:$lib.bytes,largest:$lib.largest},transport:($transport.cases|map(.exit)),
        make:["nested-audit","nested-coverage","nested-stream","nested-check","nested-proof"]}},
     {id:"nested-rejected",body:{order:["burst","nested"],scope:"ci",
        ns:($data|rows[]|select(.[0]=="rejected")|pair(2)),
        largest:[$rows[]|select(.[0] as $k|$selected|index($k))|select((.[4]|tonumber)<1)|
          {name:.[0],ns:pair(2)}]}},
     {id:"nested-cost",body:{query:"nested-speed",calls:1,metric:"utf8",precomputed:true,cli_bytes:($speed|size),
        raw_bytes:([$raw,$first,$second]|map(utf8bytelength)|add),table_bytes:($data|utf8bytelength),
        wire:"bench/nested/wire.json"}},
     {id:"nested-method",body:{machine:$ci.computer,system:$ci.system,compiler:$ci.compiler,
        wall:"sum_per_case_median",instructions:"sum_per_case_median",rss:"max_bytes",rounds:($ci.cases[0].after.exit|length),
        files:"bench/nested/ci.tsv",build:[$ci.control,$ci.candidate],
        proof:"bench/nested/Selection.lean",scope:"de_bruijn_lookup_and_application",full_equivalence:false}}] |
    if (.[1].body.rows|length)!=4 or any(.[];.body|size>1024) then error("nested_pages") else
    [{id:"nested",body:{v:1,profile:"nested",official:false,next:map(.id)}}]+. end end' \
    "$src/ci.json" "$tmp/wtn" "$src/audit.json" "$src/stream.json" "$src/transport.json" bench/burst/target.json > "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" -f "$src/arena.jq" \
    "$src/linux.json" "$src/labels.json" "$src/target.json" "$src/peak.json" "$src/rates.json" > "$tmp/linux"
jq -sce '.[0]+.[1]|.[0].body.next=map(.id)[1:]|
    if any(.[];.body|tojson|utf8bytelength>=1024) then error("node_bytes") else . end' \
    "$tmp/index" "$tmp/linux" > "$tmp/combined"
mv "$tmp/combined" "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn nested_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["nested"]}"#,' '    }' '}'
