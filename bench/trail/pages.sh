#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/trail
tmp=$(mktemp -d .build/trail/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/route/verify.sh verify trail
bash bench/relay/library.sh trail | cmp - "$src/library.json"
jq -sce --slurpfile previous bench/witness/audit.json --slurpfile ticks "$src/weights.json" --rawfile a "$src/ci.tsv" --rawfile b "$src/second.tsv" '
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
    ($cost|max_by(.ns[0]-.ns[1])) as $top |
    ($cost|map(select(.id!=$top.id))|{n:length,ns:[(map(.ns[0])|add),(map(.ns[1])|add)],
        instructions:[(map(.instructions[0])|add),(map(.instructions[1])|add)]}|.x=(.ns[0]/.ns[1])) as $rest |
    ($previous[0].cases | INDEX(.sha256)) as $before |
    ($ticks[0].inputs | INDEX(.sha256)) as $work |
    [$audit.cases[] | . as $v | $before[$v.sha256] as $u | $work[$v.sha256] as $t |
        if $u.name!=$v.name or $u.eager!=$v.eager or $v.shadow.reused!=$v.shadow.exact or
           ($t!=null and ($u.lazy.nodes!=$t.before.nodes or $v.lazy.nodes!=$t.after.nodes))
        then error("audit_scope") else
        [$v.name,$v.shadow.replayed_steps,$u.lazy.nodes,$v.lazy.nodes] +
            (if $t==null then [] else [$t.before.ticks,$t.after.ticks] end) end] as $scope |
    if $s.order!=$lib.order or $s.official or $lib.official or
        ($cost|length)!=$s.mac.n or $s.mac.n!=51 or $s.wtn.roots!=24 or $test.steps.skipped_steps!=$test.steps.replayed_steps or $test.steps.segments<1 or
        $rest.n!=50 or $s.audit.skipped_steps!=$s.audit.replayed_steps or
        $audit.reused!=$s.audit.exact or $s.audit.reused!=$s.audit.exact or
        $audit.checked!=$s.audit.planned or $s.audit.checked!=$s.audit.planned
    then error("metrics") else
    [
      {id:"trail-speed",body:($label+{mac:$perf,wtn:$wtn,mathlib:$ml})},
      {id:"trail-perf",body:($label+$perf)},
      {id:"trail-wtn",body:($label+$wtn)},
      {id:"trail-mathlib",body:($label+$ml)},
      {id:"trail-scope",body:{official:$stream.official,mac:"Apple M4",unit:["ns","instructions","rss_bytes"],
        mac_stat:"mean of two sums of medians",wtn_stat:"kernel and all roots",excluded:["load","identity"],
        wtn_unit:"ns",mathlib:"stream ABBA x3",baseline:"889020eeebed",prior:"witness"}},
      {id:"trail-delta",body:($label+{accept:$s.accept,reject:$s.reject,
        instructions_saved:($perf.instructions[0]-$perf.instructions[1]),top:$cost[-3:]|reverse,worst:$cost[:2]})},
      {id:"trail-effect",body:{order:$s.order,serial:true,columns:["input","steps_replayed","nodes0","nodes1"],
        optional:["steps0","steps1"],rows:$scope}},
      {id:"trail-audit",body:{official:false,serial:true,inputs:($audit.cases|length),planned:$audit.planned,
        segments:$audit.segments,skipped_steps:$audit.skipped_steps,replayed_steps:$audit.replayed_steps,
        matched:$audit.checked,reused:$audit.reused,exact:$audit.exact,fired:$audit.fired,compared:$audit.compared,forced:$audit.forced,
        replayed:$audit.replayed,masks:$memo.masks,perturbations:$memo.changed_values}},
      {id:"trail-tests",body:{proofs:$test.proofs,replacements:$test.cases[1:],segments:$test.steps.segments,
        steps:$test.steps.replayed_steps,stream:($stream.cases|length),golden:$golden.declarations,
        controls:($controls.cases|length),targets:["trail-check","trail-coverage","verify-trail","trail-repro"]}},
      {id:"trail-equality",body:($eq+{result:["accept","reject"],oracle:"kernel-ref",
        rules:["Eq.rec","proof irrelevance","no equality reflection"],changed_rules:false,
        source_paper:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/67/Consolidating-Equality-in-a-Proof-Irrelevant-Universe"})},
      {id:"trail-proof",body:{model:"bench/trail/Trail.lean",lemmas:["segment","resume","unique","takePath","work"],
        implementation_proved:false,program:"bench/trail/trail.blood",guards:["body","visibility","levels","constructor",
        "arity","head","field","small Nat","positive predecessor"],bound:4096,reset:["plan","arena"],scope:"one check"}},
      {id:"trail-research",body:{rule:"path sharing under deterministic recursion",changed_rules:false,
        related:["https://adam.chlipala.net/papers/EnginePOPL27/","https://conal.net/blog/posts/elegant-memoization-with-functional-memo-tries/"],applied:"exact prefix reuse",complexity:"O(k + q) transitions for q queries of a fixed path of length k below the bound"}},
      {id:"trail-without",body:($label+{removed:$top,remaining:$rest})},
      {id:"trail-local",body:($label+{mac:{n:$perf.n,x:$perf.x},removed:$top.id,without_x:$rest.x,
        wtn:{vs_lean:$wtn.vs_lean,vs_parent:$wtn.x,met:$wtn.met},mathlib_x:$lib.wall_x,
        segments:$audit.segments,steps:[$audit.skipped_steps,$audit.replayed_steps]})},
      {id:"trail-gain",body:($label+{columns:["n","wall_x","work_x","peak_ratio"],
        mac:[$perf.n,$perf.x,($perf.instructions[0]/$perf.instructions[1]),($perf.rss[1]/$perf.rss[0])],
        mathlib:[$ml.n,$lib.wall_x,$lib.instruction_x,($ml.rss[1]/$ml.rss[0])],
        wtn:{vs_lean:$wtn.vs_lean,vs_parent:$wtn.x,met:$wtn.met}})}
    ] as $p |
    [{id:"trail",body:{v:1,official:false,order:$s.order,next:($p|map(.id))}}]+$p end' \
    "$src"/{summary,library,test,stream,audit,golden,controls}.json agent/memo.json "bench/pivot/equality.json" > "$tmp/index"
jq -sce -f bench/relay/work.jq "$tmp/index" "$src"/{weights,trace,kernel}.json > "$tmp/work"
mv "$tmp/work" "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src"/{linux,labels,target,peak,rates}.json > "$tmp/linux"
reference=$(jq -er '.candidate[:12]' bench/round/ci.json)
jq -sce --rawfile history "$src/history.tsv" --arg reference "$reference" -f bench/route/score.jq \
    "$tmp/index" "$tmp/linux" "$src/linux.json" > "$tmp/scored"
jq -ec --slurpfile omission "$src/omission.json" --slurpfile groups "$src/bands.json" 'def rename: sub("^route-";"trail-");
    map(if (.id|startswith("route-")) then .id|=rename |
        if (.body.next|type)=="array" then .body.next|=map(rename)
        elif (.body.next|type)=="string" then .body.next|=rename else . end
        else . end) + [{id:"trail-bands",body:$groups[0]},{id:"trail-omit",body:$omission[0]}] | .[0].body.next=map(.id)[1:]' "$tmp/scored" > "$tmp/detailed"
jq -ec -f "$src/result.jq" "$tmp/detailed" > "$tmp/result"
jq -ec --slurpfile paired "$src/platform.json" '
    $paired[0] as $x | INDEX(.id) as $p |
    if $x.order!=$p["trail-speed"].body.order or $x.runs!=$p["trail-omit"].body.runs or
       $x.matched!=$p["trail-score"].body.matched then error("platform_scope")
    else . + [{id:"trail-platform",body:$x}] | .[0].body.next=map(.id)[1:] end' "$tmp/result" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn trail_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["trail"]}"#,' '    }' '}'
