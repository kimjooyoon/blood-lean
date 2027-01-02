#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/fields
tmp=$(mktemp -d .build/fields/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/route/verify.sh verify fields
bash bench/relay/library.sh fields | cmp - "$src/library.json"
bash bench/compose/pairs.sh fields | cmp - "$src/pairs.json"
jq -sce --slurpfile reserve bench/reserve/summary.json --slurpfile prev bench/compose/audit.json '
    . as [$s,$lib,$p,$a,$r,$b,$t,$work,$stream,$gold,$controls,$trials,$masks,$oracle] |
    ($s|{order,official}) as $label |
    ($lib|{n:.samples_per_binary,ns:.mean_wall_ns,instructions:.mean_instructions,rss:.max_rss,x:.wall_x}) as $ml |
    ($a.cases|INDEX(.sha256)) as $now |
    ($prev[0].cases|INDEX(.sha256)) as $old |
    [$work.inputs[] | . as $w | $now[.sha256] as $q | $old[.sha256] as $u |
        if $q.name!=$w.module or $q.eager!=$u.eager or $q.lazy.nodes!=$w.after.nodes or
           $u.lazy.nodes!=$w.before.nodes or $w.after.declarations!=$q.declarations or
           $q.shadow.fired!=$q.shadow.compared or $q.shadow.paths!=$q.shadow.path_replays
        then error("work") else
        {id:("fields-counts-"+($w.module|ascii_downcase)),body:($label+{module:$w.module,decls:$q.declarations,
          ticks:[$w.before.ticks,$w.after.ticks],nodes:[$w.before.nodes,$w.after.nodes],
          grouped:$q.shadow.grouped,paths:$q.shadow.paths,sha256:$w.sha256})} end] as $modules |
    ($a | {serial,grouped,paths,path_replays,path_steps,fired,compared,composed,restored,split}) as $shadow |
    if $reserve[0].official or $reserve[0].submitted or $reserve[0].order!=["fields","reserve"] or
       $s.order!=["compose","fields"] or $lib.order!=$s.order or $work.order!=$s.order or $s.official or $lib.official or
       $s.wtn.decls!=($modules|map(.body.decls)|add) or $s.wtn.roots!=24 or $s.mac.n!=51 or
       $a.paths!=$a.path_replays or $a.grouped==0 or $a.fired!=$a.compared or
       $r.n!=44 or $r.totals[11]!=$r.totals[13] or ($b.rows|length)!=8 or
       $b.paths!=$b.path_replays or $b.paths<90000 or any($b.rows[];.paths!=.path_replays or .fired!=.compared) or
       ($t.cases|length)!=14 or $t.audit.shadow.paths!=4 or $t.audit.shadow.grouped!=6
    then error("scope") else [
        {id:"fields",body:($label+{v:1,next:[]})},
        {id:"fields-result",body:($label+{mac:($s.mac|{n,x}),accept_x:$s.accept.x,reject_x:$s.reject.x,
            wtn:($s.wtn|{decls,roots,vs_lean,vs_parent:.x,met,pairs,wins}),mathlib:($ml|{x,rss}),
            paths:[$a.paths,$a.path_replays],bad:[$b.paths,$b.path_replays]})},
        {id:"fields-speed",body:($label+{mac:$s.mac,wtn:$s.wtn,mathlib:$ml})},
        {id:"fields-perf",body:($label+$s.mac)},
        {id:"fields-verdict",body:($label+($s|{accept,reject}))},
        {id:"fields-reserve",body:$reserve[0]},
        {id:"fields-range",body:{official:false,profile:"fields",decls:$s.wtn.decls,roots:$s.wtn.roots,
            columns:["role","module_pairs","lean_ns","fields_ns","vs_lean"],
            samples:[["trial",$s.wtn.pairs,$s.wtn.lean_ns,$s.wtn.ns[1],$s.wtn.vs_lean],
                ($reserve[0].wtn|["parent",.pairs,.lean_ns,.ns[0],(.lean_ns/.ns[0]*10000|round/10000)])] }},
        {id:"fields-wtn",body:($label+$s.wtn)},
        {id:"fields-mathlib",body:($label+$ml)},
        {id:"fields-pairs",body:$p},
        {id:"fields-audit",body:($shadow+{inputs:($a.cases|length),official:false})},
        {id:"fields-reject",body:($b|{n:(.rows|length),paths,path_replays,largest:(.rows|max_by(.paths)|{name,paths,verdict})})},
        {id:"fields-replay",body:($r|{n,scope,active,columns:.columns[2:],totals})},
        {id:"fields-tests",body:{roots:$t.roots,cases:($t.cases|length),accepted:($t.cases|map(select(.[2]==0))|length),
            grouped:$t.audit.shadow.grouped,paths:$t.audit.shadow.paths,golden:$gold.declarations,
            stream:($stream.cases|length),controls:($controls.cases|length),targets:["fields-check","fields-coverage","verify-fields","fields-repro"]}},
        {id:"fields-limits",body:($trials|del(.rows)+{target:"fields-limits",
            largest:(.rows|max_by(.ticks[1]-.ticks[0])),heaviest:(.rows|max_by(.ticks[0]))})},
        {id:"fields-scope",body:{wtn:"fresh kernel",includes:["declarations","roots"],excludes:["load","identity","cache"],
            platform:"macos-arm64",parent:"compose",baseline:"f089416890a5",units:["ns","bytes"],published_rank:false}},
        {id:"fields-mask-audit",body:($masks|del(.rows)+{target:"fields-masks",word_bits:64,compact_bits:62,
            wide_rule:"conservative prefix",algorithm:"reversed bit order, high pages first"})},
        {id:"fields-mask",body:($oracle+{model:"Lean.Expr",constructors:12,
            oracles:["Lean.Expr.instantiate","Lean.Expr.hasLooseBVar"],
            lemmas:["subst_agree","mask_sound","masked_subst","word_mask","word_subst"],
            assumes:["accepted selector","matching free-variable mask"],kernel_proved:false})},
        {id:"fields-research",body:{rule:"demand-driven simultaneous substitution",model:"bench/fields/Fields.lean",
            lemmas:["slot","inside","outside","demand","nested","tags","fits","replay","extend_map","run_map","select_path"],verified_kernel:false,
            related:["https://doi.org/10.1017/S0956796800000186","https://adam.chlipala.net/papers/EnginePOPL27/",
            "https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/94/Fully-Dependent-Abstract-Machines"]}}
    ] + $modules | .[0].body.next=map(.id)[1:] end' \
    "$src"/{summary,library,pairs,audit,replay,reject,test,weights,stream,golden,controls,limits,masks,oracle}.json > "$tmp/basic"
jq -sce -f bench/relay/work.jq "$tmp/basic" "$src"/{weights,trace,kernel}.json > "$tmp/work"
jq -ec --slurpfile trace "$src/trace.json" --slurpfile work "$src/weights.json" '
    def median: sort|((.[2]+.[3])/2|floor);
    [$trace[0].inputs[] | . as $t |
        ($work[0].inputs[]|select(.sha256==$t.sha256)|.after.top|INDEX(.id|tostring)) as $names |
        ($t.probes[1:]|group_by(.[0])|sort_by(-length,.[0][0])|first) as $mode |
        ($names[$mode[0][0]|tostring].decl) as $name |
        if $name==null then error("trace_name") else
        {module:$t.module,frequent:$name,count:($mode|length),slowest_median_ns:($t.probes[1:]|map(.[1])|median),
          kernel_median_ns:($t.probes[1:]|map(.[2])|median)} end] as $priority |
    . + [{id:"fields-critical",body:{parallel:true,workers:8,excluded_from_speed:true,warmup:1,samples:6,
        metric:"slowest declaration per run",modules:$priority}}] | .[0].body.next=map(.id)[1:]' "$tmp/work" > "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src"/{linux,labels,target,peak,rates}.json > "$tmp/linux"
reference=$(jq -er '.candidate[:12]' bench/round/ci.json)
jq -sce --rawfile history "$src/history.tsv" --arg reference "$reference" -f bench/route/score.jq \
    "$tmp/index" "$tmp/linux" "$src/linux.json" > "$tmp/scored"
jq -ec --slurpfile omission "$src/omission.json" --slurpfile groups "$src/bands.json" 'def rename: sub("^route-";"fields-");
    map(if (.id|startswith("route-")) then .id|=rename |
        if (.body.next|type)=="array" then .body.next|=map(rename)
        elif (.body.next|type)=="string" then .body.next|=rename else . end
        else . end) + [{id:"fields-bands",body:$groups[0]},{id:"fields-omit",body:$omission[0]}] | .[0].body.next=map(.id)[1:]' "$tmp/scored" > "$tmp/detailed"
jq -ec --slurpfile gap "$src/gap.json" --slurpfile platform "$src/platform.json" \
    -f "$src/result.jq" "$tmp/detailed" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn fields_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["fields"]}"#,' '    }' '}'
