#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/pivot
tmp=$(mktemp -d .build/pivot/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/route/verify.sh verify pivot
bash bench/relay/library.sh pivot | cmp - "$src/library.json"
jq -sce --rawfile a "$src/ci.tsv" --rawfile b "$src/second.tsv" '
    def records: split("\n")[1:-1] | map(split("\t")) | map(select(.[0]!="total" and .[0]!="accepted" and .[0]!="rejected"));
    def pairs:
        .[0] as $first | .[1] as $last |
        if ($first|map(.[0]))!=($last|map(.[0])) then error("order") else
        [range(0;($first|length)) as $j | [$first[$j],$last[$j]] |
            def avg($k): map(.[$k]|tonumber)|add/length|round;
            {id:.[0][0],ns:[avg(2),avg(3)],instructions:[avg(5),avg(6)],saved:(avg(5)-avg(6))}] end;
    . as [$s,$lib,$test,$stream,$audit,$golden,$controls,$memo,$eq] |
    ($s|{order,official}) as $label |
    ($s.mac) as $perf |
    ($s.wtn) as $wtn |
    ($lib|{n:.samples_per_binary,ns:.mean_wall_ns,instructions:.mean_instructions,rss:.max_rss}) as $ml |
    ([$a,$b]|map(records)|pairs|sort_by(.saved)) as $cost |
    if $s.order!=$lib.order or $s.official or $lib.official or
        ($cost|length)!=$s.mac.n or $s.mac.n!=51 or $s.wtn.roots!=24 or $test.steps.planned!=$test.steps.checked or
        $audit.checked!=$s.audit.planned or $s.audit.checked!=$s.audit.planned
    then error("metrics") else
    [
      {id:"pivot-speed",body:($label+{mac:$perf,wtn:$wtn,mathlib:$ml})},
      {id:"pivot-perf",body:($label+$perf)},
      {id:"pivot-wtn",body:($label+$wtn)},
      {id:"pivot-mathlib",body:($label+$ml)},
      {id:"pivot-scope",body:{official:$stream.official,mac:"Apple M4",unit:["ns","instructions","rss_bytes"],
        mac_stat:"mean of two sums of medians",wtn_stat:"kernel and all roots",excluded:["load","identity"],
        wtn_unit:"ns",mathlib:"stream ABBA x3",baseline:"d75211d6fd81",prior:"relay"}},
      {id:"pivot-delta",body:($label+{accept:$s.accept,reject:$s.reject,
        instructions_saved:($perf.instructions[0]-$perf.instructions[1]),top:$cost[-3:]|reverse,worst:$cost[:2]})},
      {id:"pivot-audit",body:{official:false,serial:true,inputs:($audit.cases|length),planned:$audit.planned,
        matched:$audit.checked,fired:$audit.fired,compared:$audit.compared,forced:$audit.forced,
        replayed:$audit.replayed,masks:$memo.masks,perturbations:$memo.changed_values}},
      {id:"pivot-tests",body:{proofs:$test.proofs,replacements:$test.cases[1:],planned:$test.steps.planned,
        checked:$test.steps.checked,stream:($stream.cases|length),golden:$golden.declarations,
        controls:($controls.cases|length),targets:["pivot-check","pivot-coverage","verify-pivot"]}},
      {id:"pivot-equality",body:($eq+{result:["accept","reject"],oracle:"kernel-ref",
        rules:["Eq.rec","proof irrelevance","no equality reflection"],changed_rules:false,
        source_paper:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/67/Consolidating-Equality-in-a-Proof-Irrelevant-Universe"})},
      {id:"pivot-proof",body:{model:"bench/pivot/Pivot.lean",lemmas:["sound","complete","merge"],
        implementation_proved:false,program:"bench/pivot/pivot.blood",slots:1,
        guards:["expression","declaration visibility","levels","constructor","arity","positive natural"],
        cached:["selectors","projection"],value_cache:false,fallback:"ordinary selection"}},
      {id:"pivot-research",body:{algorithm:"decision tree specialization",
        paper:"https://moscova.inria.fr/~maranget/papers/ml05e-maranget.pdf",
        related:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/34/Efficient-Proof-Engines-with-Lambda-DAGs",
        full_lambda_dag:false}}
    ] as $p |
    [{id:"pivot",body:{v:1,official:false,order:$s.order,next:($p|map(.id))}}]+$p end' \
    "$src"/{summary,library,test,stream,audit,golden,controls}.json agent/memo.json "$src/equality.json" > "$tmp/index"
jq -sce -f bench/relay/work.jq "$tmp/index" "$src"/{weights,trace,kernel}.json > "$tmp/work"
mv "$tmp/work" "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src"/{linux,labels,target,peak,rates}.json > "$tmp/linux"
reference=$(jq -er '.candidate[:12]' bench/round/ci.json)
jq -sce --rawfile history "$src/history.tsv" --arg reference "$reference" -f bench/route/score.jq \
    "$tmp/index" "$tmp/linux" "$src/linux.json" > "$tmp/scored"
jq -ec --slurpfile omission "$src/omission.json" --slurpfile groups "$src/bands.json" 'def rename: sub("^route-";"pivot-");
    map(if (.id|startswith("route-")) then .id|=rename |
        if (.body.next|type)=="array" then .body.next|=map(rename)
        elif (.body.next|type)=="string" then .body.next|=rename else . end
        else . end) + [{id:"pivot-bands",body:$groups[0]},{id:"pivot-omit",body:$omission[0]}] | .[0].body.next=map(.id)[1:]' "$tmp/scored" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn pivot_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["pivot"]}"#,' '    }' '}'
