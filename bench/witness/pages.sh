#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/witness
tmp=$(mktemp -d .build/witness/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/route/verify.sh verify witness
bash bench/relay/library.sh witness | cmp - "$src/library.json"
jq -sce --slurpfile stages "$src/phases.json" --slurpfile previous bench/pivot/audit.json --slurpfile ticks "$src/weights.json" --rawfile a "$src/ci.tsv" --rawfile b "$src/second.tsv" '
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
    ($previous[0].cases | INDEX(.sha256)) as $before |
    ($ticks[0].inputs | INDEX(.sha256)) as $work |
    [$audit.cases[] | . as $v | $before[$v.sha256] as $u | $work[$v.sha256] as $t |
        if $u.name!=$v.name or $u.eager!=$v.eager or $v.shadow.reused!=$v.shadow.exact or
           ($t!=null and ($u.lazy.nodes!=$t.before.nodes or $v.lazy.nodes!=$t.after.nodes))
        then error("audit_scope") else
        [$v.name,$v.shadow.reused,$u.lazy.nodes,$v.lazy.nodes] +
            (if $t==null then [] else [$t.before.ticks,$t.after.ticks] end) end] as $scope |
    if $s.order!=$lib.order or $s.official or $lib.official or
        ($cost|length)!=$s.mac.n or $s.mac.n!=51 or $s.wtn.roots!=24 or $test.steps.reused!=$test.steps.exact or $test.steps.reused<1 or
        $audit.reused!=$s.audit.exact or $s.audit.reused!=$s.audit.exact or
        $audit.checked!=$s.audit.planned or $s.audit.checked!=$s.audit.planned
    then error("metrics") else
    [
      {id:"witness-speed",body:($label+{mac:$perf,wtn:$wtn,mathlib:$ml})},
      {id:"witness-perf",body:($label+$perf)},
      {id:"witness-wtn",body:($label+$wtn)},
      {id:"witness-mathlib",body:($label+$ml)},
      {id:"witness-scope",body:{official:$stream.official,mac:"Apple M4",unit:["ns","instructions","rss_bytes"],
        mac_stat:"mean of two sums of medians",wtn_stat:"kernel and all roots",excluded:["load","identity"],
        wtn_unit:"ns",mathlib:"stream ABBA x3",baseline:"5d9011a077d2",prior:"pivot"}},
      {id:"witness-delta",body:($label+{accept:$s.accept,reject:$s.reject,
        instructions_saved:($perf.instructions[0]-$perf.instructions[1]),top:$cost[-3:]|reverse,worst:$cost[:2]})},
      {id:"witness-effect",body:{order:$s.order,serial:true,columns:["input","matched","nodes0","nodes1"],
        optional:["steps0","steps1"],rows:$scope}},
      {id:"witness-audit",body:{official:false,serial:true,inputs:($audit.cases|length),planned:$audit.planned,
        matched:$audit.checked,reused:$audit.reused,exact:$audit.exact,fired:$audit.fired,compared:$audit.compared,forced:$audit.forced,
        replayed:$audit.replayed,masks:$memo.masks,perturbations:$memo.changed_values}},
      {id:"witness-tests",body:{proofs:$test.proofs,replacements:$test.cases[1:],reused:$test.steps.reused,
        exact:$test.steps.exact,stream:($stream.cases|length),golden:$golden.declarations,
        controls:($controls.cases|length),targets:["witness-check","witness-coverage","verify-witness","witness-repro"]}},
      {id:"witness-equality",body:($eq+{result:["accept","reject"],oracle:"kernel-ref",
        rules:["Eq.rec","proof irrelevance","no equality reflection"],changed_rules:false,
        source_paper:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/67/Consolidating-Equality-in-a-Proof-Irrelevant-Universe"})},
      {id:"witness-proof",body:{model:"bench/witness/Witness.lean",lemmas:["cell","branch","keep","key"],
        implementation_proved:false,program:"bench/witness/witness.blood",selectors:1,keys:2049,key_bits:64,
        guards:["expression","visibility","levels","constant","prefix","closed operands","constructor","literal","proof type"],
        cached:["branch","direct pairs"],fresh:["current second field","continuation"],fallback:"ordinary selection"}},
      {id:"witness-research",body:{rule:"congruence under proof irrelevance",
        lean:"https://lean-lang.org/doc/reference/latest/The-Type-System/",
        paper:"https://lean-lang.org/papers/congr.pdf",
        related:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/67/Consolidating-Equality-in-a-Proof-Irrelevant-Universe",
        transitive_closure:false,changed_rules:false}},
      {id:"witness-phases",body:$stages[0]},
      {id:"witness-gain",body:($label+{columns:["n","wall_x","work_x","peak_ratio"],
        mac:[$perf.n,$perf.x,($perf.instructions[0]/$perf.instructions[1]),($perf.rss[1]/$perf.rss[0])],
        mathlib:[$ml.n,$lib.wall_x,$lib.instruction_x,($ml.rss[1]/$ml.rss[0])],
        wtn:{vs_lean:$wtn.vs_lean,vs_parent:$wtn.x,met:$wtn.met}})}
    ] as $p |
    [{id:"witness",body:{v:1,official:false,order:$s.order,next:($p|map(.id))}}]+$p end' \
    "$src"/{summary,library,test,stream,audit,golden,controls}.json agent/memo.json "bench/pivot/equality.json" > "$tmp/index"
jq -sce -f bench/relay/work.jq "$tmp/index" "$src"/{weights,trace,kernel}.json > "$tmp/work"
mv "$tmp/work" "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src"/{linux,labels,target,peak,rates}.json > "$tmp/linux"
reference=$(jq -er '.candidate[:12]' bench/round/ci.json)
jq -sce --rawfile history "$src/history.tsv" --arg reference "$reference" -f bench/route/score.jq \
    "$tmp/index" "$tmp/linux" "$src/linux.json" > "$tmp/scored"
jq -ec --slurpfile omission "$src/omission.json" --slurpfile groups "$src/bands.json" 'def rename: sub("^route-";"witness-");
    map(if (.id|startswith("route-")) then .id|=rename |
        if (.body.next|type)=="array" then .body.next|=map(rename)
        elif (.body.next|type)=="string" then .body.next|=rename else . end
        else . end) + [{id:"witness-bands",body:$groups[0]},{id:"witness-omit",body:$omission[0]}] | .[0].body.next=map(.id)[1:]' "$tmp/scored" > "$tmp/detailed"
jq -ec -f "$src/result.jq" "$tmp/detailed" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn witness_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["witness"]}"#,' '    }' '}'
