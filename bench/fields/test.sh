#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case ${2:-fields} in fields|reserve|congruent|frontier|bounded) out=.build/${2:-fields} ;; *) exit 2 ;; esac
mode=${1:-full}
tmp=$(mktemp -d "$out/tests.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/fields/FieldsTest.ndjson.gz > "$tmp/packet"
if [[ $mode == full ]]; then
    cp bench/fields/FieldsTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/FieldsTest.olean" "$tmp/FieldsTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export FieldsTest FieldsTest.{start,permuted,sparse,oddWidth,firstSwap,lastOnly,noFields,path,changed,pathSparse,lastStop,neutral,captured} | cmp - "$tmp/packet"
fi
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/audit"
jq -e '.declarations==77 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.fallback==0 and .grouped==6 and .paths==4 and .path_replays==.paths and
        .path_steps==8 and .fired==.compared and .nested>=.grouped)' "$tmp/audit" >/dev/null
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" FieldsTest 77 14 <<'TESTS'
start original 0
start permuted 1
start sparse 0
permuted sparse 1
oddWidth firstSwap 1
oddWidth lastOnly 0
firstSwap lastOnly 1
lastOnly noFields 1
path changed 1
path pathSparse 0
changed pathSparse 1
path lastStop 1
lastStop neutral 1
pathSparse captured 1
TESTS
jq -Rnc --slurpfile report "$tmp/audit" '{roots:13,audit:$report[0],cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
