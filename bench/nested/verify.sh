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
printf '%s\n' '{"arena_mutants":5,"wtn_mutants":4,"wire":true}'
