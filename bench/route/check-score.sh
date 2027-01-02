#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=route
. bench/redex/pins.sh
src=$d
tmp=$(mktemp -d "$out/scores.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
old=$("$tool" pr-run "$first")
before=.build/round/pr-$old.json
after=.build/round/pr-$run.json
jq -es '. as [$early,$full,$rates,$labels] |
    $early.runs==$full.runs and $rates.runs==$full.runs and $early.labeled==$labels.identical and
    $early.accepted==$labels.accepted and $early.rejected==$labels.rejected and
    $early.before=={n:$full.matched,ns:$full.old_wall_ns,cpu_ns:($rates.rows|map(.cpu_ns[0])|add),
        peak:$full.old_peak_rss,instructions:$full.old_instructions} and
    $early.after=={n:$full.matched,ns:$full.new_wall_ns,cpu_ns:($rates.rows|map(.cpu_ns[1])|add),
        peak:$full.new_peak_rss,instructions:$full.new_instructions}' \
    "$src/job.json" "$src/linux.json" "$src/rates.json" "$src/labels.json" >/dev/null
if test -f "$before" && test -f "$out/results-$run.zip"; then
    bash "$src/job.sh" >/dev/null
fi
if test -f "$before" && test -f "$after"; then
    "$tool" pr-rates "$first" "$second" "$before" "$after" > "$tmp/rates"
    cmp "$tmp/rates" "$src/rates.json"
fi
for mutation in '.total.cpu_ns+=1' '.rows|=reverse' '.rows[1].cpu_ns[0]+=1' '.rows[0].delta.work_ns+=1'; do
    jq -c "$mutation" "$src/rates.json" > "$tmp/bad"
    if jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" \
        --rawfile cpu "$src/linux-cpu.tsv" -f bench/nested/arena.jq "$src/linux.json" "$src/labels.json" \
        "$src/target.json" "$src/peak.json" "$tmp/bad" > "$tmp/output" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/output"
    grep -q rate_scope "$tmp/err"
done
bash "$src/pages.sh" json > "$tmp/pages"
"$tool" pr-group "$first" "$second" "$src/linux.json" accept > "$tmp/accept"
"$tool" pr-group "$first" "$second" "$src/linux.json" reject > "$tmp/reject"
jq -se '
    . as [$list,$wire,$accepted,$rejected] |
    ($list|INDEX(.id)) as $idx |
    $idx["route-score"].body as $s | $idx["route-groups"].body as $g |
    $idx["route-history"].body.rows as $history |
    $idx["route-mathlib"].body as $m |
    def g: {n:.cases,wall_ns,instructions,peak_bytes};
    def exact($m;$x): (($m-$x)|abs)<=0.000050001;
    $s.mathlib==false and $s.published_rank==false and
    $m.official==false and $m.repeats==2 and $m.scope=="macos_fifo" and
    ($m.profiles==[$m.order[0],$m.order[1]]) and
    (["wall_ns","instructions"]|all(. as $k|
        $m.strictly_lower_all_pairs[$k]==([$m[$k][0][] as $a|$m[$k][1][] as $b|$b<$a]|all))) and
    ([$s.vs[].base]|unique|length)==3 and
    ($s.vs|all(. as $v|($history|map(select(.[0]==$v.base))) as $row|
        ($row|length)==1 and exact($v.wall_x;$row[0][1]/$s.wall_ns) and
        exact($v.work_x;$row[0][2]/$s.instructions) and exact($v.rss_ratio;$s.peak_bytes/$row[0][3]))) and
    $g.accept==($accepted|g) and $g.reject==($rejected|g) and
    $s.run==$g.runs[1] and $s.matched==($accepted.cases+$rejected.cases) and
    $s.wall_ns==($accepted.wall_ns[1]+$rejected.wall_ns[1]) and
    $s.instructions==($accepted.instructions[1]+$rejected.instructions[1]) and
    $s.peak_bytes==([$accepted.peak_bytes[1],$rejected.peak_bytes[1]]|max) and
    $wire.score.first_id==1 and $wire.score.includes_handshake==false and
    $wire.score.before.queries==["route-linux","route-target","route-history"] and
    $wire.score.after.queries==["route-score"] and
    $wire.score.before.calls==3 and $wire.score.after.calls==1 and
    $wire.score.after.cli_bytes==($s|tojson|utf8bytelength+1) and
    $wire.score.after.mcp_reply_bytes<768 and
    (["cli_bytes","mcp_request_bytes","mcp_reply_bytes"]|all(. as $k|
        $wire.score.after[$k]>0 and $wire.score.after[$k]<$wire.score.before[$k]))' \
    "$tmp/pages" "$src/wire.json" "$tmp/accept" "$tmp/reject" >/dev/null
printf '%s\n' '{"rate_mutants":4,"groups":2,"score":true}'
