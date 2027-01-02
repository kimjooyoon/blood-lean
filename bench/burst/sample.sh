#!/bin/bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
test "$(uname -s)" = Darwin
profile=burst
. bench/scratch/profile.sh
tmp=$(mktemp -d .build/burst/sample.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
mkdir -p "$tmp/bench/round"
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
cp bench/round/Golden.ndjson.gz "$tmp/bench/round/"
sed 's/^build --pgo /build --symbols --pgo /' bench/round/profile.sh > "$tmp/bench/round/profile.sh"
test "$(grep -c '^build --symbols --pgo ' "$tmp/bench/round/profile.sh")" = 2
kit=$PWD/.tools/blood/blood
(cd "$tmp" && sh bench/round/profile.sh "$kit" "$(xcrun --find llvm-profdata)" arena burst) >&2
exe=$tmp/.build/round/arena
jq -rse '. as [$p,$t] | $t.instructions.selected[].name as $key |
    ($p.cases|map(select(.name==$key))|if length==1 then first else error("missing") end) |
    if (.name|test("^perf/[a-z0-9-]+$")) and (.expected=="accept" or .expected=="reject")
    then [.name,.expected,.sha256]|@tsv else error("input") end' bench/burst/linux.json bench/burst/target.json > "$tmp/rows"
while IFS=$'\t' read -r name expected sha; do
    side=good
    code=0
    if [[ $expected == reject ]]; then side=bad; code=1; fi
    path=.build/arena-2027-01-01/$side/$name.ndjson
    printf '%s  %s\n' "$sha" "$path" | shasum -a 256 -c -s
    "$exe" "$path" &
    pid=$!
    sampled=0
    sample "$pid" 2 1 -file "$tmp/report" >&2 || sampled=$?
    result=0
    wait "$pid" || result=$?
    test "$result" = "$code"
    test "$sampled" = 0
    awk -v name="$name" -f bench/burst/stack.awk "$tmp/report" >> "$tmp/selected"
    rm "$tmp/report"
done < "$tmp/rows"
cat "$tmp/selected"
