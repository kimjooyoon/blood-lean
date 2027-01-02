#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-trail}
case "$profile" in trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/trail/TrailTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==47 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.segments==10 and .skipped_steps==46 and .skipped_steps==.replayed_steps and .forced==.replayed and .fired==.compared and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/trail/TrailTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/TrailTest.olean" "$tmp/TrailTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export TrailTest TrailTest.{later,shorter,longer,switched,outside,nested,fallback,altered,wide,generic} | cmp - "$tmp/packet"
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" TrailTest 47 10 <<'CASES'
original original 0
later shorter 1
shorter longer 1
shorter switched 1
longer switched 1
switched outside 1
later nested 1
nested fallback 1
fallback altered 1
fallback wide 0
altered wide 1
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:10,steps:($report[0].shadow|del(.grouped,.paths,.path_steps,.path_replays,.composed,.restored)),
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
