#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/shared
out=.build/shared
tmp=$(mktemp -d "$out/test.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bin=$PWD/$out/meter
inputs=$PWD/.build/wtn
mkdir -p "$tmp"/bench/retention
for m in Chain Budget; do
    "$bin" "$inputs/$m.ndjson" > "$tmp/$m.json"
    cmp "$p/$m.json" "$tmp/$m.json"
    "$bin" "$inputs/$m.ndjson" | cmp - "$tmp/$m.json"
done
bash "$p/report.sh" "$tmp/Chain.json" "$tmp/Budget.json" | cmp - "$p/report.json"
for change in '.[0].contexts[5]+=1' '.[1].local[2]=0' '.[2].contexts[2]=1' '.[3].observed[3]+=2' \
              '.[4].peak[3]=0' '.[5].skipped=1' '.[6].resets+=1' '.[7].decls-=1' '.[1:]'; do
    jq -c "$change" "$tmp/Chain.json" > "$tmp/mutated"
    if bash "$p/report.sh" "$tmp/mutated" > "$tmp/result" 2> "$tmp/log"; then exit 1; fi
    test ! -s "$tmp/result"
    grep -q 'projection_scope' "$tmp/log"
done
for change in '.[0].widths[0]=256' '.[0].sha256=""' '.[0].ends[0]=0' '.[0].ends|=.[0:-1]' '.[0:16]'; do
    jq -c "$change" bench/retention/owners.json > "$tmp/bench/retention/owners.json"
    if (cd "$tmp" && "$bin" "$inputs/Chain.ndjson") > "$tmp/result" 2> "$tmp/log"; then exit 1; fi
    test ! -s "$tmp/result"
    grep -Eq '^(Owner(Width|Span|Missing|Count)|RunCount)$' "$tmp/log"
done
