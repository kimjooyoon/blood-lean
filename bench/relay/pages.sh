#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/relay
tmp=$(mktemp -d .build/relay/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/route/verify.sh verify relay
bash "$src/library.sh" | cmp - "$src/library.json"
jq -sce --rawfile a "$src/ci.tsv" --rawfile b "$src/second.tsv" '
    def rows: split("\n")|.[1:]|map(select(length>0)|split("\t"));
    def focus($id):
        map(map(select(.[0]==$id))|if length!=1 then error("focus") else .[0] end)
        | def avg($i): map(.[$i]|tonumber)|add/length|round;
        [$id,avg(2),avg(3),avg(5),avg(6),(map(.[8]|tonumber)|max),(map(.[9]|tonumber)|max)];
    . as [$s,$lib,$test,$stream,$audit,$golden,$controls] |
    ($s|{official,order}) as $label |
    ($lib|{mean_wall_ns,mean_instructions,max_rss,samples_per_binary}) as $mathlib |
    ($label+($s|{profile,mac,wtn})+{mathlib:$mathlib}) as $speed |
    ([$a,$b]|map(rows)) as $table |
    [
      {id:"relay-speed",body:$speed},
      {id:"relay-perf",body:($label+($s|{profile,mac,accept,reject,batches})+{unit:"sum of file medians",cpu:"M4"})},
      {id:"relay-wtn",body:($label+{wtn:$s.wtn,scope:"kernel+roots",cpu:"M4",verdict_cache:false,excluded:["read","identity"]})},
      {id:"relay-mathlib",body:($label+{mathlib:$mathlib,stream:$lib.stream,batches:$lib.batches,wall_range_ns:$lib.wall_range_ns,instruction_range:$lib.instruction_range})},
      {id:"relay-hot",body:($label+{columns:["case","ns0","ns1","instructions0","instructions1","rss0","rss1"],
         rows:[$table|focus("perf/magma-list-deep-n36"),focus("perf/magma-list-pair-n21")]})},
      {id:"relay-audit",body:{official:false,serial:true,inputs:($audit.cases|length),chains:$s.audit.chains,exact:$s.audit.identical,
         hops:$s.audit.forwarded,forced:$s.audit.forced,replayed:$s.audit.replayed,branch_checks:$s.audit.compared,
         fallback:($audit.cases|map(.eager.fallback+.lazy.fallback+.shadow.fallback)|add)}},
      {id:"relay-tests",body:{official:false,golden:$golden.declarations,controls:($controls.cases|length),
         streamed:($stream.cases|length),bytes:$stream.bytes,proofs:$test.proofs,
         swap_accepted:($test.cases[1:]|map(select(.[2]==0))|length),swap_rejected:($test.cases|map(select(.[2]==1))|length),
         commands:["relay-check","relay-coverage","verify-relay"]}},
      {id:"relay-proof",body:{model:"bench/relay/Composition.lean",lemmas:["collapse","resume","ignore","project"],
         program:"bench/relay/relay.blood",chunk:32,implementation_proved:false,erasure:false,
         checks:["relay-proof","relay-audit"],prior:"route"}},
      {id:"relay-research",body:{subject:"representation sharing",venue:"POPL 2027",system:"MEngine",output:"Rocq",
         source:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/34/Efficient-Proof-Engines-with-Lambda-DAGs",ported:false,next:["relay-proof"]}}
    ] as $p |
    if ($p[1:4]|map(.body)|add|{profile,official,order,mac,wtn,mathlib})!=$speed or
       ($p|any(.body|tojson|utf8bytelength>650)) or $s.mac.n!=51
    then error("relay_pages") else
    [{id:"relay",body:{v:1,official:false,order:$s.order,next:($p|map(.id))}}]+$p end' \
    "$src/summary.json" "$src/library.json" "$src/test.json" "$src/stream.json" "$src/audit.json" \
    "$src/golden.json" "$src/controls.json" > "$tmp/index"
jq -sce -f "$src/work.jq" "$tmp/index" "$src"/{weights,trace,kernel}.json > "$tmp/work"
mv "$tmp/work" "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src"/{linux,labels,target,peak,rates}.json > "$tmp/linux"
reference=$(jq -er '.candidate[:12]' bench/round/ci.json)
jq -sce --rawfile history "$src/history.tsv" --arg reference "$reference" -f bench/route/score.jq \
    "$tmp/index" "$tmp/linux" "$src/linux.json" > "$tmp/scored"
jq -ec --slurpfile groups "$src/bands.json" 'def rename: sub("^route-";"relay-");
    map(if (.id|startswith("route-")) then .id|=rename |
        if (.body.next|type)=="array" then .body.next|=map(rename)
        elif (.body.next|type)=="string" then .body.next|=rename else . end
        else . end) + [{id:"relay-bands",body:$groups[0]}] | .[0].body.next=map(.id)[1:]' "$tmp/scored" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn relay_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["relay"]}"#,' '    }' '}'
