#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/apart
out=.build/apart
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for f in input pages; do shasum -a 256 -c -s "$src/$f.sha256"; done
jq -es --slurpfile labels bench/standings.json --slurpfile lib "$src/stream.json" \
    --slurpfile prev bench/nested/ci.json --slurpfile wt bench/nested/kernel.json '
    . as [$a,$b,$c,$d,$wire,$audit,$cases] |
    ($a|del(.cases))==($b|del(.cases)) and ($a.cases!=$b.cases) and
    $a.control==$prev[0].candidate and $a.candidate==$lib[0].arena and
    $c.binaries==$d.binaries and $c.binaries[2]==$wt[0].binaries[3] and
    $c.source==$d.source and $a.source==$c.source and $a.patch==$c.patch and $c.patch==$d.patch and
    ($lib[0].cases|map([.name,.sha256,.bytes]))==($labels[0].missing|map([.name,.sha256,.size])) and
    ($lib[0].cases|map(.bytes)|add)==$lib[0].bytes and ($lib[0].cases|map(.bytes)|max)==$lib[0].largest and
    ($lib[0].cases|all(.exit==0)) and $audit.files==$audit.accept+$audit.reject and
    ($audit.compared|map(.file)|unique|length)==13 and
    ($audit.compared|all(.reference=="TypeMismatch")) and
    ($cases.cases|map(.exit))==[0,1,0,0,1,1,1,0,0,0,0,0] and
    ($cases.cases|map(select(.reference=="TypeMismatch").name))==["literal","field","stuck"] and
    $wire.query=="apart-speed" and $wire.cli_bytes<512 and $wire.mcp_reply_bytes<768' \
    "$src/ci.json" "$src/second.json" "$src/kernel.json" "$src/repeat.json" "$src/wire.json" "$src/audit.json" "$src/controls.json" >/dev/null
bash "$src/pages.sh" json > "$tmp/pages"
jq -e --slurpfile wire "$src/wire.json" '
    (.[1].body|tojson|utf8bytelength)+1==$wire[0].cli_bytes and
    (map(select(.id=="apart-cost"))[0].body.cli_bytes==$wire[0].cli_bytes) and
    (map(select(.id=="apart-rule"))[0].body.full_equivalence==false)' "$tmp/pages" >/dev/null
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
