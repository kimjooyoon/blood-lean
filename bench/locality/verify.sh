#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=stream
. bench/scratch/profile.sh
dir=bench/locality
bin=.build/locality
tmp=$(mktemp -d "$bin/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
(cd "$dir" && verify_hashes sha256)
verify_hashes bench/stream/input.sha256
verify_hashes agent/stack.sha256
reject() {
    if "$@" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    test -s "$tmp/err"
}
sh "$dir/report.sh" wtn > "$tmp/ref"
jq -e '.decls==3525 and .roots==24 and .recheck_ns.pairs==64' "$tmp/ref" >/dev/null
sh "$dir/report.sh" total > "$tmp/total"
jq -e '.decls==14078 and .roots==462 and .recheck_ns.pairs==160' "$tmp/total" >/dev/null
for change in '.runs|=reverse' '.runs|=.[0:3]' '.runs[0].interface=0' '.runs[0].plan_sha256=""' \
    '.official=true' '.include_plan_time=true' '.proof_cache=true' '.order="AABB"' '.workers=1' \
    '.runs[2].kernel_ns|=.[1:]' '.runs[1].roots_ns[0]=0' '.runs[3].schedule[3]+=1' \
    '.runs[4].bad_proofs=0' '.runs[1].bad_cuts=13' '.runs[2].roots+=1' '.runs[2].export_sha256="0"'; do
    jq -c "$change" "$dir/samples.json" > "$tmp/bad"
    reject sh "$dir/report.sh" total "$tmp/bad"
done
jq -c '.scope="public" | .runs|=.[0:3]' "$dir/samples.json" > "$tmp/pub"
sh "$dir/report.sh" public "$tmp/pub" >/dev/null
reject sh "$dir/report.sh" wtn "$tmp/pub"
reject sh "$dir/report.sh" total "$tmp/pub"
reject sh "$dir/report.sh" invalid
sh "$dir/pool.sh" > "$tmp/pooled"
jq -e '.roots==24 and .decls==3525 and .recheck_ns.pairs==128' "$tmp/pooled" >/dev/null
reject sh "$dir/pool.sh" "$dir/samples.json"
jq -c '.cpu="invalid"' "$dir/repeat.json" > "$tmp/changed"
reject sh "$dir/pool.sh" "$tmp/changed"
for change in '.decls=0' '.plan.balanced.cuts[2]=0' '.plan.balanced.cuts=[]' '.plan.current.cuts[1]+=1' '.export_sha256=""'; do
    jq -c ".[0] | $change" "$dir/plans.json" > "$tmp/bad"
    reject "$bin/race" golden "$tmp/bad"
done
for change in '.plan.balanced.loads[0]+=1' '.plan.current.total.misses=10000000' '.plan.serial.cuts[0]=1' '.plan.balanced.predicted=0'; do
    jq -c ".[0] |= ($change)" "$dir/plans.json" > "$tmp/bad"
    sha=$(jq -c '.[0]' "$tmp/bad" | shasum -a 256 | cut -d' ' -f1)
    jq -c --arg hash "$sha" '.runs[0].plan_sha256=$hash' "$dir/samples.json" > "$tmp/matched"
    reject sh "$dir/report.sh" wtn "$tmp/matched" "$tmp/bad"
done
reject "$bin/meter" missing
reject "$bin/meter" golden 2330
reject "$bin/meter" golden -1
reject "$bin/meter" golden unknown
jq -c '.[0]' "$dir/plans.json" > "$tmp/good"
"$bin/race" golden "$tmp/good" > "$tmp/run"
jq -ce --slurpfile proof "$tmp/run" '.runs[0]=$proof[0]' "$dir/samples.json" > "$tmp/live"
sh "$dir/report.sh" golden "$tmp/live" > "$tmp/summary"
jq -e '.decls==2330 and .roots==112 and .bad_proofs==2' "$tmp/summary" >/dev/null
cat "$tmp/ref"
