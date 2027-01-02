#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=stream
. bench/scratch/profile.sh
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
(cd bench/stream && verify_hashes sha256)
verify_hashes bench/stream/input.sha256
verify_hashes agent/stack.sha256
make -s -f bench/stream/Makefile stream-report > "$tmp/report"
cmp "$tmp/report" bench/stream/summary.json
jq -e '.check|.accepted==10 and .masks==2109440 and .boundaries=={"accepted":32,"rejected":32}' "$tmp/report" >/dev/null
for key in wtn mathlib phases check; do
    make -s -f bench/stream/Makefile stream-node KEY="$key" > "$tmp/slice"
    jq -ce --arg k "$key" '.[$k]' "$tmp/report" > "$tmp/want"
    cmp "$tmp/slice" "$tmp/want"
done
reject() {
    if "$@" >"$tmp/out" 2>"$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    test -s "$tmp/err"
}
for mutation in '.official=true' '.samples[1].exit[4]=1' '.samples[0].max_rss[0]=0' '.samples[1].instructions|=.[1:]' '.samples|=reverse' '.input=.source' '.binaries[1]=.binaries[0]'; do
    jq -c "$mutation" bench/stream/release.json > "$tmp/changed"
    reject "$out/compare" read "$tmp/changed"
done
for mutation in '.runs[0].records[1].work.checked-=1' '.runs[1].summary.read_ns+=1' '.patch=""'; do
    jq -c "$mutation" bench/stream/phase.json > "$tmp/changed"
    reject .build/agent/split read-stream "$tmp/changed"
done
reject .build/agent/split read-stream agent/phase.json
reject .build/agent/split read bench/stream/phase.json
reject "$out/measure" kernel agent/kernel.json total
reject "$out/measure" kernel pool bench/stream/kernel.json bench/stream/kernel.json total
"$out/measure" kernel pool bench/stream/repeat.json bench/stream/kernel.json total > "$tmp/invert"
"$out/measure" kernel pool bench/stream/kernel.json bench/stream/repeat.json total > "$tmp/equal"
cmp "$tmp/invert" "$tmp/equal"
jq -e '.nodes.root.keys==["wtn","mathlib","phases","check"]' bench/stream/graph.json >/dev/null
