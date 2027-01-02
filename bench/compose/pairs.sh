#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-compose}
case "$profile" in compose|fields|reserve|congruent|frontier|retention|bounded) ;; *) exit 2 ;; esac
src=bench/$profile
out=.build/$profile
tmp=$(mktemp -d "$out/compare.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
pair() { "$out/measure" kernel pool "$1" "$2" pairs; }
pair "$src/kernel.json" "$src/repeat.json" > "$tmp/pairs"
pair "$src/repeat.json" "$src/kernel.json" | cmp - "$tmp/pairs"
jq -e --slurpfile measured "$src/summary.json" '
    .all.pairs==32 and .all.wins==$measured[0].wtn.wins and (.per_visit*.all.pairs)==$measured[0].wtn.runs and
    .chain.wins+.budget.wins==.all.wins and .parent_first.wins+.trial_first.wins==.all.wins and
    all((.all,.chain,.budget,.parent_first,.trial_first);.wins+.ties<=.pairs and
        .ratio_ppm==(.ratio_ppm|sort) and (.ratio_ppm|length)==3)' "$tmp/pairs" >/dev/null
for batch in kernel repeat; do
    jq -c '.visits |= map(if .tool==2 then .ns|=map(2000)
        elif .tool==3 then .ns|=map(1000) else . end)' \
        "$src/$batch.json" > "$tmp/$batch"
done
pair "$tmp/kernel" "$tmp/repeat" | jq -e 'all((.all,.chain,.budget,.parent_first,.trial_first);
    .wins==.pairs and .ties==0 and .ratio_ppm==[2000000,2000000,2000000])' >/dev/null
for mutation in '.visits[0].tool=2' '.visits[2].ns[1]=0' '.visits[3].roots+=1' '.visits[4].export_sha256="bad"'; do
    jq -c "$mutation" "$src/repeat.json" > "$tmp/changed"
    if pair "$src/kernel.json" "$tmp/changed" > "$tmp/reply" 2>&1; then exit 1; fi
    grep -Eq 'scratch_(visit|clock)' "$tmp/reply"
done
if pair "$src/kernel.json" "$src/kernel.json" > "$tmp/reply" 2>&1; then exit 1; fi
grep -q scratch_duplicate "$tmp/reply"
cat "$tmp/pairs"
