#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/frontier
bash bench/reserve/summary.sh frontier | jq -ce --slurpfile effect "$src/effect.json" --slurpfile clocks "$src/timing.json" \
    --slurpfile p "$src/pairs.json" --slurpfile audit "$src/audit.json" --slurpfile trial "$src/ci.json" '
    $effect[0] as $m | $clocks[0] as $t | $audit[0] as $a | $p[0] as $r |
    if .order!=["congruent","frontier"] or $m.official or .mac.n!=51 or .wtn.runs!=224 or .wtn.pairs!=32 or
       .wtn.met!=(.wtn.vs_lean>=10000) or .wtn.vs_lean!=(.wtn.lean_ns/.wtn.ns[1]) or
       .wtn.x!=(.wtn.ns[0]/.wtn.ns[1]) or $r.all.wins!=.wtn.wins or $r.numerator!=.order[0] or
       .mathlib.n!=6 or $t.in_speed or $t.roots or ($t.instrumented|not) or
       ($t.rows|map(.decls)|add)!=.wtn.decls or any($t.rows[];.share<0 or .share>1) or
       $a.per_pass.accepted!=45 or $a.per_pass.rejected!=25 or ($a.synthetic|not) or $a.repeats!=3 or
       $m.baseline!=$trial[0].control or $m.candidate!=$trial[0].candidate
    then error("frontier_scope") else
    del(.submitted) + {platform:"macos-arm64",mathlib_in_mac:false,
      outcome:{accepted:$m.accepted,rejected:$m.rejected},
      wtn:(.wtn+{ratio_ppm:$r.all.ratio_ppm,cache:false,parse:false,identity:false}),
      mathlib:(.mathlib+{stream:true}),audit:{runs:($a.repeats*($a.per_pass.accepted+$a.per_pass.rejected)),
        synthetic:true,workers:$a.workers},declaration_share:($t.rows|map({module,share}))}
    end'
