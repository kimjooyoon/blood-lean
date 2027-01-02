#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-burst}
case "$profile" in burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
tmp=$(mktemp -d .build/$profile/transport.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
cp bench/burst/Transport.lean "$tmp/"
lean -R "$tmp" -DwarningAsError=true -o "$tmp/Transport.olean" "$tmp/Transport.lean"
LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export Transport \
    Transport.{seed,control,reduced,irrelevant,constant,projected} > "$tmp/original"
for name in original control constant projected; do
    file=$tmp/$name
    if [[ $name != original ]]; then
        jq -cse --arg name "$name" '
            def only: if length==1 then .[0] else error("transport_count") end;
            def idx($ns;$key): map(select(.str.pre==$ns and .str.str==$key).in)|only;
            def value($i): map(select(.thm.name==$i).thm.value)|only;
            idx(0;"Transport") as $ns |
            idx($ns;"seed") as $s | idx($ns;$name) as $t |
            value($s) as $v | value($t) as $old |
            if $v==$old or $v>=$old then error("transport_order") else
            .[] | if .thm.name==$t then .thm.value=$v else . end end' "$tmp/original" > "$file"
    fi
    expected=0
    case "$name" in constant|projected) expected=1 ;; esac
    rc=0
    .lake/build/bin/kernel-ref --environment "$file" > "$tmp/out" 2>"$tmp/err" || rc=$?
    test "$rc" = "$expected"
    if [[ $rc == 1 ]]; then
        grep -Fq "(kernel) declaration type mismatch, 'Transport.$name'" "$tmp/err"
    else
        jq -e '.checked==24 and .theorems==10 and .mutants==0' "$tmp/out" >/dev/null
    fi
    for mode in pool serial; do
        got=0
        args=("$file")
        if [[ $mode == serial ]]; then args=(--serial "$file"); fi
        .build/$profile/arena "${args[@]}" || got=$?
        test "$got" = "$rc"
    done
    printf '%s\t%s\t%s\n' "$name" "$rc" "$(shasum -a 256 "$file" | cut -d' ' -f1)" >> "$tmp/rows"
done
jq -Rn --arg profile "$profile" '[inputs|split("\t")|{name:.[0],exit:(.[1]|tonumber),sha256:.[2]}] |
    if (map(.sha256)|unique|length)!=4 then error("transport_duplicates") else
    {engines:["lean",$profile,($profile+"-serial")],cases:.} end' -c < "$tmp/rows"
