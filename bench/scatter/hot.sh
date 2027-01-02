#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=$1
for mod in Chain Budget math; do
    interval=1
    if [[ $mod == math ]]; then interval=2; fi
    LC_ALL=C awk -v t="$interval" '
        NR==1 && $0 ~ ("every " t " millisecond") {valid=1}
        /^Sort by top of stack, same collapsed \(when >= 5\):/ {on=1; next}
        on && /^$/ {on=0; end=1}
        on && /leaner_leaner\.Hc\./ {
            if ($NF !~ /^[0-9]+$/ || $NF<5) exit 2
            split($1,word,"\\$")
            sub(/^leaner_leaner\.Hc\./, "", word[2])
            count[word[2]] += $NF
        }
        END {
            if (!valid || !end || !count["eval_app"] || !count["infer_app"]) exit 3
            for (f in count) print f, count[f]
        }' "$src/$mod.sample" |
    jq -Rsc --arg mod "$mod" --argjson ms "$interval" '
        [split("\n")[] | select(length>0)|split(" ")|[.[0],(.[1]|tonumber)]]|sort_by(-.[1],.[0])|
        {module:(if $mod=="math" then "Mathlib" else $mod end),period_ms:$ms,
        reported_Hc:(map(.[1])|add),top:.[0:6]}'
done | jq -sce --slurpfile pins bench/frontier/timing.json --slurpfile lib bench/bounded/mathlib.json '
    {profile:"bounded",host:$lib[0].cpu,tool:"sample",unit:"top of stack thread observations",
     scope:"Hc",report_min:5,symbols:true,timing:false,
     rows:[.[] as $r | $r + (if $r.module=="Mathlib" then
       {sha256:$lib[0].sha256,passes:1,mode:"arena"}
       else (($pins[0].rows[]|select(.module==$r.module))|{sha256,passes:520,mode:"profile",workers:8}) end)]}
    |if (.rows|length)==3 then . else error("stack_inputs") end'
