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
    (map(select(.id=="apart-rule"))[0].body.full_equivalence==false) and
    (map(select(.id=="apart-linux")|.body|tojson|utf8bytelength+1)==[$wire[0].arena.cli_bytes]) and
    $wire[0].arena.mcp_reply_bytes<768 and
    (map(select(.id=="apart-route"))[0].body.official==false)' "$tmp/pages" >/dev/null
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
if test -f ".build/round/pr-53262871318.json" && test -f "$out/results-53267220225.zip"; then
    bash "$src/job.sh" >/dev/null
fi
if test -f ".build/round/pr-53262871318.json" && test -f ".build/round/pr-53267220225.json"; then
    .build/round/compare pr-rates 696@d02eb47d0554 696@d594a7b643e9 \
        .build/round/pr-{53262871318,53267220225}.json > "$tmp/rates"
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
printf '%s\n' '{"arena_mutants":5,"wtn_mutants":4,"rate_mutants":4,"wire":true}'
