#!/bin/bash
set -euo pipefail
out=$1
tmp=$2
mode=$3
suite=$4
count=$5
theorems=$6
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
    "$out/smoke" --serial arena-env "$file" | jq -e --argjson rc "$expected" --argjson count "$count" --argjson theorems "$theorems" '
        if $rc==0 then .decision=="accept" and .checked==$count and .theorems==$theorems
        else .decision=="reject" and .code=="TypeMismatch" end' >/dev/null
    if [[ $mode == full ]]; then
        rc=0
        .lake/build/bin/kernel-ref --environment "$file" > "$tmp/out" 2> "$tmp/error" || rc=$?
        test "$rc" = "$expected"
        if [[ $rc == 1 ]]; then grep -Fq "(kernel) declaration type mismatch, '$suite.$name'" "$tmp/error"; fi
        for serial in "" --serial; do
            rc=0
            "$out/arena" $serial "$file" || rc=$?
            test "$rc" = "$expected"
        done
    fi
    printf '%s\t%s\t%s\n' "$seed" "$name" "$expected" >> "$tmp/rows"
done
