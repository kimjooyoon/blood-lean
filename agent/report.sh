#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d .build/agent/reports.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
result() {
    jq -ce --arg key "$1" --slurpfile pins tests/fixtures/semantics.json -f agent/result.jq "$2"
}
result total agent/transfers.json | jq -e '
    .cells==83318 and .accepted==2025 and .rejected==81293 and .asymmetric==3 and
    .previous_inferences==1530 and .inferences==486 and .comparisons==62349 and
    .previous_packed_bytes==2546 and .packed_bytes==2442 and .calls==5 and .response_bytes>.packed_bytes' >/dev/null
jq -c '.[0:3]' agent/transfers.json > "$tmp/public"
result public "$tmp/public" > "$tmp/public-stats"
result public agent/transfers.json > "$tmp/full-stats"
cmp "$tmp/public-stats" "$tmp/full-stats"
jq -e '.cells==82980 and .comparisons==62011 and .previous_inferences==1506 and
    .inferences==462 and .pairs==27 and .wins_vs_previous<=.pairs' "$tmp/public-stats" >/dev/null
for key in total wtn all; do
    if result "$key" "$tmp/public" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    grep -q 'transfer_report' "$tmp/err"
done
for change in 'reverse' 'del(.[1])' '.[2].export_sha256=.[1].export_sha256' '.[1].n-=1'; do
    jq -c "$change" "$tmp/public" > "$tmp/mutant"
    if result public "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    grep -q 'transfer_report' "$tmp/err"
done
result wtn agent/transfers.json | jq -e '
    .cells==338 and .accepted==24 and .rejected==314 and .comparisons==338 and
    .previous_inferences==24 and .inferences==24 and .calls==2' >/dev/null
jq -e '.rebuild | .archive+.added+.accepted==505 and .mathlib and .binders==1456' agent/local.json >/dev/null
measure=.build/agent/measure
"$measure" kernel pool agent/kernel.json agent/repeat.json all > "$tmp/pooled"
cmp "$tmp/pooled" agent/pooled.tsv
"$measure" kernel pool agent/repeat.json agent/kernel.json all > "$tmp/swapped"
cmp "$tmp/swapped" "$tmp/pooled"
if "$measure" kernel pool agent/kernel.json agent/kernel.json total > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
test ! -s "$tmp/out"
grep -qx scratch_duplicate "$tmp/err"
for change in '.cpu="other"' '.os="other"' '.compiler="other"' '.binaries[0]=.patch' '.visits[-1].roots+=1' '.visits[-1].ns[2]=0'; do
    jq -c "$change" agent/repeat.json > "$tmp/mutant"
    if "$measure" kernel pool agent/kernel.json "$tmp/mutant" total > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q '^scratch_' "$tmp/err"
done
for change in 'reverse' 'del(.[1])' '.[0].format="groups"' '.[0].accepted+=1' '.[0].inferences=1' \
    '.[0].comparisons-=1' '.[2].target_classes=0' '.[2].donor_classes+=1' '.[1].previous_packed_bytes=1' \
    '.[0].previous_inferences+=1' '.[0].previous_ns[1]=0' '.[3].inferences+=1' \
    '.[1].individual_ns=[0,1,2]' '.[1].median_x=0' '.[1].mcp.calls=0' '.[-1].named.request_bytes=0' \
    '.[3].rows_sha256=.[0].rows_sha256' '.[2].plain_bytes+=1' '.[-1].packed_bytes=0'; do
    jq -c "$change" agent/transfers.json > "$tmp/mutant"
    if result total "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q 'transfer_report' "$tmp/err"
done
jq -ce --arg key all -f agent/counts.jq agent/counts.json > "$tmp/stats"
jq -e 'map(.decls)==[2330,1931,1594,838926] and all(.[]; .evaluations_saved>0 and .lookups_saved>0)' "$tmp/stats" >/dev/null
jq -se '
    (.[0]|map(.export_sha256)) == ([(.[1][]|select(.module=="golden" or .module=="Chain" or .module=="Budget")|.export_sha256)] +
        [.[2].cases[]|select(.name=="mathlib")|.sha256])' agent/counts.json agent/transfers.json agent/extras.json >/dev/null
for change in '.[0].pass[2].equal-=1' '.[1].pass[0].checked-=1' '.[2].pass[1].reused=0' '.[3].pass[1].occupied=999999999'; do
    jq -c "$change" agent/counts.json > "$tmp/mutant"
    if jq -ce --arg key all -f agent/counts.jq "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    grep -q 'fusion_counts' "$tmp/err"
done
for change in '.bound.calls=5' '.single.request_bytes-=1' '.single_start.calls=1' '.cells-=1' '.manifest_bytes=0'; do
    jq -c "$change" agent/batch.json > "$tmp/mutant"
    if jq -ce --slurpfile runs agent/transfers.json -f agent/batch.jq "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    grep -q 'batch_frames' "$tmp/err"
done
jq -se '.[0].runs[0].source_sha256==.[1].source and .[0].patch==.[1].patch and
    .[0].runs[0].input_sha256==([.[1].cases[]|select(.name=="mathlib")][0].sha256)' agent/phase.json agent/extras.json >/dev/null
.build/agent/split read agent/phase.json > "$tmp/phase"
jq -e 'length==2 and all(.[]; .read_ns>0 and .kernel_ns>0 and .full_retired>.parse_retired)' "$tmp/phase" >/dev/null
for change in '.official=true' '.runs[1]=.runs[0]' '.runs[0].input_sha256=.patch' '.runs[1].records[1].work.checked-=1' \
    '.runs[0].records[1].work.kernel_ns=0' '.runs[0].summary.read_ns+=1' '.runs[0].records|=reverse'; do
    jq -c "$change" agent/phase.json > "$tmp/mutant"
    if .build/agent/split read "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q '^phase_' "$tmp/err"
done
