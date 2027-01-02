#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/nested
out=.build/nested
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for f in input pages; do shasum -a 256 -c -s "$src/$f.sha256"; done
jq -es --slurpfile labels bench/standings.json --slurpfile stream "$src/stream.json" '
    . as [$gold,$audit,$raw,$a,$b,$wire] |
    [ $audit.cases[].shadow ] as $rows |
    $gold.declarations==2330 and $gold.shadow.single>0 and $gold.shadow.nested>0 and
    $gold.shadow.fired==$gold.shadow.compared and $gold.shadow.fallback==0 and
    $audit.serial and ($audit.official|not) and ($audit.cases|map(.name))==["Chain","Budget","magma-list-pair-n7","magma-list-deep-n21"] and
    ($rows|all(.fired==.compared and .nested>0 and .single>0 and .single+.nested<=.fired and
        .fallback==0 and .projected==.confirmed)) and
    (["fired","compared","nested","single"]|all(. as $k|($rows|map(.[$k])|add)==$audit[$k])) and
    ($audit.cases|all(.eager.fallback==0 and .lazy.fallback==0)) and
    ($a.binaries==$b.binaries and $a.source==$b.source and $a.patch==$raw.patch and $a.patch==$b.patch) and
    ($audit.cases|all(. as $case|if (.name=="Chain" or .name=="Budget") then
        ([$a.visits[]|select(.module==$case.name)|.export_sha256]|unique)==[.sha256]
        else ([$raw.cases[]|select(.name==("perf/"+$case.name))|.sha256]|unique)==[.sha256] end)) and
    ($stream[0].cases|map([.name,.sha256,.bytes]))==($labels[0].missing|map([.name,.sha256,.size])) and
    $wire.query=="nested-speed" and $wire.cli_bytes<512 and $wire.mcp_reply_bytes<768' \
    "$src/golden.json" "$src/audit.json" "$src/ci.json" "$src/kernel.json" "$src/repeat.json" "$src/wire.json" >/dev/null
bash "$src/pages.sh" json > "$tmp/pages"
jq -e --slurpfile wire "$src/wire.json" '
    (.[1].body|tojson|utf8bytelength)+1==$wire[0].cli_bytes and
    ([.[]|select(.id=="nested-linux")|.body|tojson|utf8bytelength+1]==[$wire[0].arena.cli_bytes]) and
    $wire[0].arena.mcp_reply_bytes<768 and
    (map(select(.id=="nested-cost"))[0].body.cli_bytes==$wire[0].cli_bytes)' "$tmp/pages" >/dev/null
for mutation in '.official=true' '.cases[0].before.instructions[0]=0' '.cases[0].after.exit[0]=1' '.cases|=reverse' '.control=.candidate'; do
    jq -c "$mutation" "$src/ci.json" > "$tmp/bad"
    if "$out/measure" table "$tmp/bad" total > "$tmp/result" 2> "$tmp/error"; then exit 1; fi
    test ! -s "$tmp/result"
    grep -q '^scratch_' "$tmp/error"
done
for mutation in '.official=true' '.visits[0].checked+=1' '.visits[0].ns[0]=0' '.visits|=reverse'; do
    jq -c "$mutation" "$src/kernel.json" > "$tmp/bad"
    if "$out/measure" kernel "$tmp/bad" total > "$tmp/result" 2> "$tmp/error"; then exit 1; fi
    test ! -s "$tmp/result"
    grep -q '^scratch_' "$tmp/error"
done
jq -es '. as [$early,$full,$rates,$labels] |
    $early.runs==$full.runs and $rates.runs==$full.runs and $early.labeled==$labels.identical and
    $early.accepted==$labels.accepted and $early.rejected==$labels.rejected and
    $early.before=={n:$full.matched,ns:$full.old_wall_ns,cpu_ns:($rates.rows|map(.cpu_ns[0])|add),
        peak:$full.old_peak_rss,instructions:$full.old_instructions} and
    $early.after=={n:$full.matched,ns:$full.new_wall_ns,cpu_ns:($rates.rows|map(.cpu_ns[1])|add),
        peak:$full.new_peak_rss,instructions:$full.new_instructions}' \
    "$src/job.json" "$src/linux.json" "$src/rates.json" "$src/labels.json" >/dev/null
if test -f ".build/round/pr-53258454229.json" && test -f "$out/results-53262871318.zip"; then
    bash "$src/job.sh" >/dev/null
fi
if test -f ".build/round/pr-53258454229.json" && test -f ".build/round/pr-53262871318.json"; then
    .build/round/compare pr-rates 696@c4548072e920 696@d02eb47d0554 \
        .build/round/pr-{53258454229,53262871318}.json > "$tmp/rates"
    cmp "$tmp/rates" "$src/rates.json"
fi
for mutation in '.total.cpu_ns+=1' '.rows|=reverse' '.rows[1].cpu_ns[0]+=1' '.rows[0].delta.work_ns+=1'; do
    jq -c "$mutation" "$src/rates.json" > "$tmp/bad"
    if jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" \
        --rawfile cpu "$src/linux-cpu.tsv" -f "$src/arena.jq" "$src/linux.json" "$src/labels.json" \
        "$src/target.json" "$src/peak.json" "$tmp/bad" > "$tmp/output" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/output"
    grep -q rate_scope "$tmp/err"
done
printf '%s\n' '{"arena_mutants":5,"wtn_mutants":4,"rate_mutants":4,"wire":true}'
