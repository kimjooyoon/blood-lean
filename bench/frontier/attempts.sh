#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/frontier
tmp=$(mktemp -d "$out/steps.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for m in Chain Budget; do
    file=.build/wtn/$m.ndjson
    digest=$(shasum -a 256 "$file"|cut -d' ' -f1)
    for name in attempts extended; do
        "$out/$name" workers "$file" 8 --raw > "$tmp/$name"
    done
    test "$(shasum -a 256 "$file"|cut -d' ' -f1)" = "$digest"
    jq -sce --arg m "$m" --arg hash "$digest" --slurpfile t bench/frontier/timing.json '
        ($t[0].rows|map(select(.module==$m))|first) as $ref |
        if $ref.sha256!=$hash or length!=2 or any(.[];length!=7 or
           any(.[];(.lanes|length)!=8 or (.lanes|map(.decls)|add)!=$ref.decls))
        then error("attempt_coverage") else
        map(map(.lanes|{code6:(map(.retries)|add),max:(map(.largest)|max)})) |
        if any(.[]; (map(.code6)|unique|length)!=1) then error("unstable_retries") else
        {module:$m,decls:$ref.decls,code6:map(.[0].code6),max_first_steps:map(map(.max)|max)}
        end end' "$tmp/attempts" "$tmp/extended" >> "$tmp/rows"
done
jq -sce '{timing:false,scope:"first Hc.attempt per declaration",workers:8,repeats:7,
          caps:[16384,24576],selected:16384,rows:.}' "$tmp/rows"
