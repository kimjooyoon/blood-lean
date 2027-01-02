#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-bounded}
case "$profile" in bounded|scatter|span|horner) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
case "$mode" in smoke|full) ;; *) exit 2 ;; esac
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/bounded/BoundedTest.ndjson.gz > "$tmp/packet"
if [[ $mode == full ]]; then
    cp bench/bounded/BoundedTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/BoundedTest.olean" "$tmp/BoundedTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export BoundedTest BoundedTest.{early,neighbor,late,erased,first,second,higher,lambda} | cmp - "$tmp/packet"
    "$out/audit" "$tmp/packet" > "$tmp/audit"
    jq -e '.checked==51 and .matched>0 and .stopped>0 and .max_grant==64 and .invalid==0 and .fallback==0' "$tmp/audit" >/dev/null
    for m in Chain Budget; do
        "$out/audit" ".build/wtn/$m.ndjson" > "$tmp/$m"
        jq -e '.tried>0 and .fallback==0 and .invalid==0' "$tmp/$m" >/dev/null
    done
fi
names=(early neighbor late erased first second higher lambda)
values=(2 3 2 2 3 2 3 2)
{
    echo 'original original 0'
    for ((i=1;i<8;i++)); do
        for ((j=0;j<i;j++)); do
            printf '%s %s %s\n' "${names[j]}" "${names[i]}" "$((values[j]!=values[i]))"
        done
    done
} > "$tmp/pairs"
bash bench/relay/mutations.sh "$out" "$tmp" "$mode" BoundedTest 51 8 < "$tmp/pairs"
jq -Rnce '[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]|if length==29 then . else error("pairs") end' < "$tmp/rows" > "$tmp/cases"
if [[ $mode == smoke ]]; then
    jq -ce '.cases' bench/bounded/test.json | cmp - "$tmp/cases"
    exit 0
fi
jq -sce --arg digest "$(shasum -a 256 "$tmp/packet" | cut -d" " -f1)" '
    {sha256:$digest,roots:8,accepted:([.[0][]|select(.[2]==0)]|length),rejected:([.[0][]|select(.[2]==1)]|length),
     cases:.[0],fixture:.[1],serial:[.[2],.[3]],timing:false}' "$tmp"/{cases,audit,Chain,Budget}
