#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p .build/burst
tmp=$(mktemp -d .build/burst/data.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
for feed in fifo stdin; do
    a=bench/burst/$feed.json
    b=bench/burst/$feed-2.json
    .build/round/compare burst-summary "$feed" "$a" > "$tmp/a"
    .build/round/compare burst-summary "$feed" "$b" > "$tmp/b"
    jq -sce --arg feed "$feed" -f bench/burst/view.jq "$a" "$b" "$tmp/a" "$tmp/b" \
        bench/pipe/results.json bench/burst/stream.json bench/fold/mathlib.json > "$tmp/$feed"
done
.build/burst/measure kernel pool bench/burst/kernel.json bench/burst/repeat.json total > "$tmp/wtn"
.build/burst/measure table bench/burst/ci.json total > "$tmp/mac"
jq -sce --rawfile local "$tmp/mac" --slurpfile phases bench/burst/phases.json --rawfile k bench/burst/kernel.json --rawfile r bench/burst/repeat.json '
    def short: (.*10000|round)/10000;
    def size: tojson|utf8bytelength+1;
    def mean: add/length|floor;
    . as [$fifo,$stdin,$raw,$coverage,$audit,$semantics,$checked,$wtn] |
    ($phases[0].records) as $samples |
    ($local|split("\n")|.[1]|split("\t")|.[1:]|map(tonumber)) as $ci |
    [[$samples[0],$samples[3]],[$samples[1],$samples[2]]] as $pair |
    ($coverage.cases|map(select(.name=="mathlib"))|first) as $source |
    if $phases[0].archive!=$raw.archive or $phases[0].pgo or $phases[0].official or
       ($samples|map(.profile))!=["pipe","burst","burst","pipe"] or
       ($samples|any(.checked!=838926 or .declarations!=.checked or .expressions!=113031998 or
           .workers!=8 or .mode!="check" or .read_ns<=0 or .kernel_ns<=0)) or
       ($pair|any((map(.binary)|unique|length)!=1)) or ($samples|map(.binary)|unique|length)!=2 or
       $ci[0]!=51 or ($ci|length)!=10 or $coverage.official or ($coverage.cases|length)!=10 or ($coverage.cases|any(.exit!=0)) or
       $source.sha256!=$raw.sha256 or $semantics.trials!=$semantics.matched or $semantics.trials==0
    then error("burst_cases") else
    [{id:"burst-fifo",body:$fifo},{id:"burst-stdin",body:$stdin},
     {id:"burst-wtn",body:($wtn|{scope:"kernel+roots",decls,roots,runs,pairs,wins,lean_ns,fold_ns,burst_ns:.trial_ns,
        vs_lean:(.vsLean|short),vs_fold:(.vs_fold|short),goal_x,max_ns,meets_target})},
     {id:"burst-scope",body:{sha256:$source.sha256,bytes:$source.bytes,cpu:$raw.cpu,os:$raw.os,compiler:$raw.compiler,
        before:$raw.baseline,after:$raw.candidate,order:"ABBA",rounds:2,rss_rounds:[1,2],footprint_rounds:[1,2],fresh_process:true,
        feed_count:(($source.bytes/1048576)|ceil),final_bytes:($source.bytes%1048576)}},
     {id:"burst-checks",body:{matched:$semantics.matched,trials:$semantics.trials,
        universal_equivalence:$semantics.universal_equivalence,streamed:($coverage.cases|length),
        bytes:$coverage.bytes,archive:$checked.archive,added:$checked.added,binders:$checked.binders,audit:$audit}}] |
     {official:false,wtn:{vs_lean:(.[2].body.vs_lean),vs_fold:(.[2].body.vs_fold)},
        mathlib_vs_pipe:{fifo:$fifo.elapsed_x,stdin:$stdin.elapsed_x}} as $speed |
     .+[{id:"burst-cost",body:{query:"burst-speed",calls:1,cli_bytes:($speed|size),metric:"utf8",precomputed:true,
           separate:{calls:3,cli_bytes:(.[0:3]|map(.body|size)|add)},
           wtn:{raw_files:2,raw_bytes:($k+$r|utf8bytelength),cli_bytes:(.[2].body|size)}}},
         {id:"burst-method",body:{input:"NDJSON",training:"std.tasks.Tasks.Deterministic",run:"std.tasks.PoolTasks",
            formula:"3*moves+initial=initial*4^k",scope:"consecutive_4x_growth",lean:"bench/burst/Burst.lean",
            targets:["burst-rebuild","burst-smoke","burst-proof","burst-kernel","burst-fifo","burst-stdin","burst-phases","burst-ci"],
            makefile:"bench/burst/Makefile",reading:{arrays:"https://arxiv.org/abs/2211.11009",
              alpha:"https://arxiv.org/abs/2401.02948",sharing:"https://arxiv.org/abs/1907.06101"}}},
         {id:"burst-speed",body:$speed},
         {id:"burst-phases",body:{official:false,pgo:false,feed:"fifo",profiles:["pipe","burst"],n:2,
            checked:$samples[0].checked,expressions:$samples[0].expressions,workers:$samples[0].workers,
            mean_read_parse_ns:($pair|map(map(.read_ns)|mean)),mean_kernel_ns:($pair|map(map(.kernel_ns)|mean))}},
         {id:"burst-local",body:{official:false,mathlib:false,profiles:["fold","burst"],perf_cases:$ci[0],
            wall_ns:[$ci[1],$ci[2]],wall_x:($ci[3]|short),instructions:[$ci[4],$ci[5]],instructions_x:($ci[6]|short),
            max_rss_bytes:[$ci[7],$ci[8]]}}] |
     [{id:"burst",body:{v:1,official:false,profile:"burst",input:["mathlib","wtn"],
        mathlib_baseline:"pipe",feed_bytes:1048576,next:map(.id)}}]+. end' \
    "$tmp/fifo" "$tmp/stdin" bench/burst/fifo.json bench/burst/stream.json bench/burst/audit.json \
    bench/semantics.json bench/burst/checks.json "$tmp/wtn" > "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn burst_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["burst"]}"#,' '    }' '}'
