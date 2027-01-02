#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-apart}
case "$profile" in apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
tmp=$(mktemp -d "$out/controls.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
if [[ ${1:-} == smoke ]]; then
    gzip -dc bench/apart/Controls.ndjson.gz > "$tmp/original"
else
    cp bench/apart/Controls.lean "$tmp/"
    lean -R "$tmp" -DwarningAsError=true -o "$tmp/Controls.olean" "$tmp/Controls.lean"
    LEAN_PATH="$PWD/$tmp" .lake/build/bin/blood-lean-export Controls \
        Controls.{seed,literal,beta,boxed,irrelevant,field,index,fallback,proj,stuck,same,iota,reduced,proof,erased,raw,eta,unit,unique} > "$tmp/original"
    gzip -dc bench/apart/Controls.ndjson.gz | cmp - "$tmp/original"
fi
while read -r source name expected; do
    file=$tmp/$name
    if [[ $name != original ]]; then
        jq -cse --arg name "$name" --arg source "$source" '
            def only: if length==1 then .[0] else error("control_count") end;
            def idx($ns;$key): map(select(.str.pre==$ns and .str.str==$key).in)|only;
            def value($i): map(select(.thm.name==$i).thm.value)|only;
            idx(0;"Controls") as $ns |
            idx($ns;$source) as $s | idx($ns;$name) as $t |
            value($s) as $v | value($t) as $old |
            if $v==$old or $v>=$old then error("control_order") else
            .[] | if .thm.name==$t then .thm.value=$v else . end end' "$tmp/original" > "$file"
    fi
    if [[ ${1:-} == smoke ]]; then
        "$out/smoke" --serial arena-env "$file" | jq -e --argjson expected "$expected" '
            if $expected==0 then .decision=="accept" and .checked==60 and .theorems==21
            else .decision=="reject" and .code=="TypeMismatch" end' >/dev/null
        continue
    fi
    rc=0
    .lake/build/bin/kernel-ref --environment "$file" > "$tmp/out" 2>"$tmp/err" || rc=$?
    test "$rc" = "$expected"
    if [[ $rc == 1 ]]; then
        grep -Fq "(kernel) declaration type mismatch, 'Controls.$name'" "$tmp/err"
    else
        jq -e '.checked==60 and .theorems==21 and .mutants==0' "$tmp/out" >/dev/null
    fi
    for mode in pool serial; do
        got=0
        args=("$file")
        if [[ $mode == serial ]]; then args=(--serial "$file"); fi
        "$out/arena" "${args[@]}" || got=$?
        test "$got" = "$rc"
    done
    "$out/shadow" "$file" > "$tmp/pair"
    jq -ce --arg name "$name" --arg source "$source" --argjson exit "$rc" \
        --arg sha "$(shasum -a 256 "$file" | cut -d' ' -f1)" '
        if (.primary=="accept")!=($exit==0) then error("verdict")
        else {name:$name,seed:$source,exit:$exit,primary,reference,sha256:$sha} end' "$tmp/pair" >> "$tmp/rows"
done <<'CASES'
original original 0
seed literal 1
seed beta 0
boxed irrelevant 0
boxed field 1
index fallback 1
proj stuck 1
proj same 0
iota reduced 0
proof erased 0
raw eta 0
unit unique 0
CASES
if [[ ${1:-} == smoke ]]; then exit 0; fi
jq -sc --arg profile "$profile" 'if length!=12 or (map(.sha256)|unique|length)!=12 or
    (map(select(.primary=="NumeralClash").name)!=["literal","field"]) or
    (map(select(.primary=="NeutralClash").name)!=["stuck"]) or
    (map(select(.primary=="TypeMismatch").name)!=["fallback"]) then error("controls") else
    {engines:["lean",$profile,($profile+"-serial"),"shadow"],cases:.} end' "$tmp/rows"
