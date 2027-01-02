#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
export LC_ALL=C
out=.build/congruent
tmp=$(mktemp -d "$out/observe.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
root=.build/arena-2027-01-01
case ${1:-replay} in
    replay)
        ulimit -s 65520
        for file in "$root"/{good,bad}/perf/*.ndjson .build/wtn/{Chain,Budget}.ndjson; do
            name=${file##*/}
            key=${name%.ndjson}
            hash=$(shasum -a 256 "$file"|cut -d' ' -f1)
            invalid=false
            case "$file" in */bad/*) invalid=true ;; esac
            "$out/replay" "$file" | jq -ec --arg key "$key" --arg sha "$hash" --argjson bad "$invalid" '
                if .rejected!=$bad or .hits!=.replayed or .checked==0 or .spent>256*.compared then
                    error($key)
                else [$key,$sha,.checked,.rejected,.compared,.exhausted,.hits,.replayed,.distinct_types,.distinct_terms,
                    .positive,.negative,.spent,.fallback] end' >> "$tmp/rows"
        done
        jq -sce --slurpfile a bench/fields/replay.json --slurpfile b bench/fields/reject.json --slurpfile w bench/fields/weights.json '
            ([$a[0].rows[]|[.[0],.[1],.[2],false]]+[$b[0].rows[]|[(.name|split("/")[-1]),.sha256,.at,true]]+
             [$w[0].inputs[]|[.module,.sha256,.after.declarations,false]]) as $scope |
            if length!=54 or ([.[][0:4]]|sort)!=($scope|sort) or
               any(.[];.[6]!=.[7] or .[6]!=(.[10]+.[11])) or
               (any(.[];.[0]=="magma-list-pair-n21" and .[6]>0 and .[8]>0 and .[9]>0)|not)
            then error("scope") else {
                columns:["name","sha256","checked","reject","comparisons","exhausted","hits","replayed",
                    "distinct_types","distinct_terms","true","false","spent","fallback"],
                max_depth:16384,n:length,negative:map(select(.[3]))|length,active:map(select(.[6]>0))|length,
                hits:map(.[6])|add,replayed:map(.[7])|add,rows:.} end' "$tmp/rows" ;;
    weights)
        for file in "$root"/good/perf/magma-*.ndjson .build/wtn/{Chain,Budget}.ndjson; do
            name=${file##*/}
            hash=$(shasum -a 256 "$file"|cut -d' ' -f1)
            for variant in fields congruent; do
                ".build/$variant/weights" "$file" > "$tmp/$variant"
                ".build/$variant/weights" "$file" | cmp - "$tmp/$variant"
            done
            test "$hash" = "$(shasum -a 256 "$file"|cut -d' ' -f1)"
            jq -sce --arg name "${name%.ndjson}" --arg sha "$hash" '
                if any(.[];.fallback!=0 or .ticks<=0 or .nodes<=0) or .[0].declarations!=.[1].declarations
                then error($name) else {name:$name,sha256:$sha,n:.[0].declarations,
                   ticks:map(.ticks),nodes:map(.nodes),retries:map(.retries),
                   top:map(.top[0]|[.id,.decl,.ticks,.nodes])} end' "$tmp/fields" "$tmp/congruent" >> "$tmp/rows"
        done
        jq -sce --slurpfile trial bench/congruent/replay.json '
            if length!=8 or any(.[];. as $r|all($trial[0].rows[]; .[:3]!=[$r.name,$r.sha256,$r.n]))
            then error("scope") else {unit:"Hc.step_on",order:["fields","congruent"],repeats:2,rows:.} end' "$tmp/rows" ;;
    *) exit 2 ;;
esac
