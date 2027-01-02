#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-route}
case "$profile" in route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/route/RouteTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==29 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.paired==4 and .four==4 and .fired==8 and .compared==8 and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/route/RouteTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/RouteTest.olean" "$tmp/RouteTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export RouteTest RouteTest.{warm,ff,ft,tf,tt} | cmp - "$tmp/packet"
fi
while read -r seed name expected; do
    file=$tmp/packet
    if [[ $name != original ]]; then
        file=$tmp/mutant
        jq -cse --arg seed "$seed" --arg name "$name" '
            def id($k): [ .[]|select(.str.str==$k)|.in ]|if length==1 then .[0] else error("name") end;
            id($seed) as $s | id($name) as $t |
            map(select(.thm.name==$s).thm.value) as $old |
            map(select(.thm.name==$t).thm.value) as $new |
            if ($old|length)!=1 or ($new|length)!=1 or $old[0]>=$new[0] then error("order") else
            .[] | if .thm.name==$t then .thm.value=$old[0] else . end end' "$tmp/packet" > "$file"
    fi
    "$out/smoke" --serial arena-env "$file" | jq -e --argjson rc "$expected" '
        if $rc==0 then .decision=="accept" and .checked==29 and .theorems==5
        else .decision=="reject" and .code=="TypeMismatch" end' >/dev/null
    if [[ $mode == full ]]; then
        rc=0
        .lake/build/bin/kernel-ref --environment "$file" > "$tmp/out" 2> "$tmp/error" || rc=$?
        test "$rc" = "$expected"
        if [[ $rc == 1 ]]; then grep -Fq "(kernel) declaration type mismatch, 'RouteTest.$name'" "$tmp/error"; fi
        for serial in "" --serial; do
            rc=0
            "$out/arena" $serial "$file" || rc=$?
            test "$rc" = "$expected"
        done
    fi
    printf '%s\t%s\t%s\n' "$seed" "$name" "$expected" >> "$tmp/rows"
done <<'CASES'
original original 0
ff ft 1
ff tf 1
ff tt 0
ft tf 0
ft tt 1
tf tt 1
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:5,steps:($report[0].shadow|del(.grouped,.paths,.path_steps,.path_replays,.composed,.restored,.segments,.skipped_steps,.replayed_steps,.reused,.exact,.planned,.checked,.forwarded,.chains,.identical,.forced,.replayed)),
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
