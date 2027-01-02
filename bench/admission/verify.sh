#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=admission
. bench/scratch/profile.sh
dir=bench/admission
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
(cd "$dir" && verify_hashes sha256)
verify_hashes bench/admission/input.sha256
verify_hashes bench/stream/input.sha256
verify_hashes agent/stack.sha256
sh "$dir/report.sh" all > "$tmp/all"
cmp "$tmp/all" "$dir/summary.json"
for key in wtn process mathlib direct cache checks context; do
    sh "$dir/report.sh" "$key" > "$tmp/part"
    jq -ce --arg key "$key" '.[$key]' "$tmp/all" > "$tmp/want"
    cmp "$tmp/part" "$tmp/want"
done
for key in public total wtn Chain Budget golden surface step-tests; do
    jq -ce --arg key "$key" --slurpfile plans bench/locality/plans.json \
        -f "$dir/history.jq" "$dir/history.json" > "$tmp/scope"
done
reject() {
    if "$@" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    test -s "$tmp/err"
}
reject "$out/watch" invalid
reject sh "$dir/report.sh" unknown
reject "$out/measure" kernel pool "$dir/kernel.json" "$dir/kernel.json" total
for change in '.visits|=reverse' '.revisions|=reverse' '.visits[0].interfaces=1' '.visits[2].interfaces=0' \
    '.visits[2].peak_rss=0' '.visits[3].retired=0' '.visits[3].identity_ns|=.[1:]' '.visits[4].load_ns[0]=0' \
    '.visits[5].ns[3]=0' '.visits[10].roots=0' '.visits[35].checked+=1' '.patch="0"' '.official=true'; do
    jq -c "$change" "$dir/kernel.json" > "$tmp/bad"
    reject "$out/measure" kernel "$tmp/bad" total
done
for change in '.[1].candidate.hits+=1' '.[0].control.displaced=0' '.[0].control.eval+=1' '.[4].export_sha256=""' \
    '.[1].candidate.sites[1].bypassed=0' '.[3].control.sites[0].bypassed=1' '.[4].candidate.sites[0].value=1' \
    '.[2].candidate.fallback+=1' '.[2].candidate.resets=1' '.[0].candidate.reread=10000000' '.[0:3]' 'reverse'; do
    jq -c "$change" "$dir/history.json" > "$tmp/bad"
    reject jq -ce --arg key wtn --slurpfile plans bench/locality/plans.json -f "$dir/history.jq" "$tmp/bad"
done
for change in '.official=true' '.samples[0].checker="696"' '.samples[1].exit[2]=1' '.samples[0].wall_ns|=.[1:]' '.input=.source'; do
    jq -c "$change" "$dir/release.json" > "$tmp/bad"
    reject "$out/compare" read "$tmp/bad"
done
for change in '.cases|=reverse' '.cases[0].after.exit[0]=1' '.cases[1].before.checker="695"' '.cases[3].sha256=""'; do
    jq -c "$change" "$dir/extras.json" > "$tmp/bad"
    reject "$out/measure" table "$tmp/bad" total
done
jq -ce '.wtn' "$tmp/all"
