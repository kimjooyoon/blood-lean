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
    .inferences==1530 and .calls==5 and .response_bytes>.packed_bytes' >/dev/null
result wtn agent/transfers.json | jq -e '
    .cells==338 and .accepted==24 and .rejected==314 and .inferences==24 and .calls==2' >/dev/null
jq -e '.rebuild | .archive+.added+.accepted==505 and .mathlib and .binders==1456' agent/local.json >/dev/null
for change in 'reverse' 'del(.[1])' '.[0].format="groups"' '.[0].accepted+=1' '.[0].inferences=1' \
    '.[1].individual_ns=[0,1,2]' '.[1].median_x=0' '.[1].mcp.calls=0' '.[-1].named.request_bytes=0' \
    '.[3].rows_sha256=.[0].rows_sha256' '.[2].plain_bytes+=1' '.[-1].packed_bytes=0'; do
    jq -c "$change" agent/transfers.json > "$tmp/mutant"
    if result total "$tmp/mutant" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q 'transfer_report' "$tmp/err"
done
