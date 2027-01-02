#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-pivot}
case "$profile" in pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
tmp=$(mktemp -d "$out/equality.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/pivot/CastProbe.ndjson.gz > "$tmp/packet"
if [[ $mode == full ]]; then
    cp bench/pivot/CastProbe.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/CastProbe.olean" "$tmp/CastProbe.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export CastProbe \
        CastProbe.{selfEq,openEq,source,cycle,nested,values,paths,samePath,otherPath,propFirst,propBoth} | cmp - "$tmp/packet"
fi
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" CastProbe 29 14 <<'CASES'
original original 0
selfEq openEq 1
source cycle 0
source nested 1
source values 1
source paths 1
cycle nested 1
paths samePath 0
paths otherPath 1
samePath otherPath 1
propFirst propBoth 0
CASES
jq -Rnc '{declarations:29,roots:11,theorems:14,source:"bench/pivot/CastProbe.lean",
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
