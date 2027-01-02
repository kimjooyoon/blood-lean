#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/congruent
bash bench/reserve/summary.sh congruent | jq -ce --slurpfile effect "$src/effect.json" --slurpfile w "$src/weights.json" \
    --slurpfile a "$src/replay.json" --slurpfile library "$src/library.json" --slurpfile test "$src/test.json" '
    ($a[0]) as $audit |
    ($effect[0]) as $mac |
    ($w[0].rows|map(select(.name=="magma-list-pair-n21"))|first) as $row |
    ($audit.rows|map(select(.[0]==$row.name))|first) as $hits |
    if $row.sha256!=$hits[1] or $row.n!=$hits[2] or
       $audit.n!=54 or $audit.hits!=$audit.replayed or $hits[6]<1 or $hits[6]!=$hits[7] or
       $test[0].audit.positive<1 or $test[0].audit.negative<1 or
       $w[0].order!=.order or .wtn.runs!=224 or .wtn.roots!=24 or .mac.n!=51 or
       $row.ticks[0]<=$row.ticks[1] or $row.nodes[0]<=$row.nodes[1] or $mac.accepted_input.wall_x<=1 or
       .wtn.met!=(.wtn.vs_lean>=10000) or .wtn.vs_lean!=(.wtn.lean_ns/.wtn.ns[1]) or .mathlib.n!=$library[0].samples_per_binary
    then error("congruence") else
    del(.submitted) + {platform:"macos-arm64",mathlib_in_mac:false,
        outcome:{accepted:$mac.accepted,rejected:$mac.rejected},
        bottleneck:($row + $mac.accepted_input + {hits:$hits[6],replayed:$hits[7]}),
        remainder:([0,1]|map(. as $i|$mac.total.ns[$i]-$mac.accepted_input.ns[$i])),
        small:$mac.small,
        other49:([0,1]|map(. as $i|$mac.total.ns[$i]-$mac.accepted_input.ns[$i]-$mac.small.ns[$i])),
        replay:($audit|del(.rows,.columns)),unit:$w[0].unit}
    end'
