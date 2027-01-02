#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/relay
mode=${1:-full}
tmp=$(mktemp -d "$out/cases.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/relay/RelayTest.ndjson.gz > "$tmp/packet"
"$out/smoke" branches "$tmp/packet" --serial > "$tmp/shadow"
jq -e '.declarations==55 and .eager.fallback==0 and .lazy.fallback==0 and
    (.shadow|.chains==6 and .identical==6 and .forwarded==11 and .forced==2 and .replayed==2 and .fired==.compared and .fallback==0)' "$tmp/shadow" >/dev/null
if [[ $mode == full ]]; then
    cp bench/relay/RelayTest.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/RelayTest.olean" "$tmp/RelayTest.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export RelayTest RelayTest.{dependentCase,keep,send,both,capture,ignore,le,gt,eq} | cmp - "$tmp/packet"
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
        if $rc==0 then .decision=="accept" and .checked==55 and .theorems==9
        else .decision=="reject" and .code=="TypeMismatch" end' >/dev/null
    if [[ $mode == full ]]; then
        rc=0
        .lake/build/bin/kernel-ref --environment "$file" > "$tmp/out" 2> "$tmp/error" || rc=$?
        test "$rc" = "$expected"
        if [[ $rc == 1 ]]; then grep -Fq "(kernel) declaration type mismatch, 'RelayTest.$name'" "$tmp/error"; fi
        for serial in "" --serial; do
            rc=0
            "$out/arena" $serial "$file" || rc=$?
            test "$rc" = "$expected"
        done
    fi
    printf '%s\t%s\t%s\n' "$seed" "$name" "$expected" >> "$tmp/rows"
done <<'CASES'
original original 0
keep send 1
keep capture 0
keep ignore 1
send both 1
send ignore 1
both capture 1
capture ignore 1
gt eq 1
CASES
jq -Rnc --slurpfile report "$tmp/shadow" '{proofs:9,steps:$report[0].shadow,
    cases:[inputs|split("\t")|[.[0],.[1],(.[2]|tonumber)]]}' < "$tmp/rows"
