#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-relay}
case "$profile" in relay|pivot|witness|trail|compose|fields) ;; *) exit 2 ;; esac
out=.build/$profile
tmp=$(mktemp -d "$out/audit.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
tool=$out/lab-trial
for file in .build/wtn/{Chain,Budget}.ndjson .build/arena-2027-01-01/good/perf/{magma-list-pair-n7,magma-list-pair-n21,magma-list-deep-n36}.ndjson; do
    name=$(basename "$file" .ndjson)
    digest=$(shasum -a 256 "$file" | cut -d' ' -f1)
    "$tool" branches "$file" --serial > "$tmp/report"
    jq -ec --arg profile "$profile" --arg name "$name" --arg digest "$digest" '
        if (($profile!="witness" and ($profile!="trail" and ($profile!="compose" and $profile!="fields"))) or (.shadow.reused==.shadow.exact and
           ($name!="magma-list-pair-n21" or .shadow.reused>190000))) and
           (($profile!="pivot" and ($profile!="witness" and ($profile!="trail" and ($profile!="compose" and $profile!="fields")))) or (.shadow.planned==.shadow.checked and
           ($name!="magma-list-deep-n36" or .shadow.planned>800000))) and
           (($profile!="trail" and ($profile!="compose" and $profile!="fields")) or (.shadow.skipped_steps==.shadow.replayed_steps and
           ($name!="magma-list-deep-n36" or (.shadow.skipped_steps>800000 and .shadow.segments>0 and .lazy.nodes<200000)))) and
           (($profile!="compose" and $profile!="fields") or (.shadow.composed>0 and .shadow.composed==.shadow.restored and
           ($name!="magma-list-pair-n21" or .shadow.composed>200000))) and
           ($profile!="fields" or (.shadow.paths==.shadow.path_replays and .shadow.grouped<=.shadow.nested and
            .shadow.path_steps>=.shadow.paths and .shadow.path_steps<=3*.shadow.paths)) and
           .eager.fallback==0 and .lazy.fallback==0 and .shadow.fallback==0 and
           .shadow.fired==.shadow.compared and .shadow.chains==.shadow.identical and
           .shadow.forwarded>=.shadow.chains and .shadow.forced==.shadow.replayed and
           (if $name=="magma-list-deep-n36" then .shadow.forced>0 else .shadow.chains>0 end) and .shadow.projected==.shadow.confirmed and
           .shadow.nested+.shadow.single+.shadow.paired+.shadow.four<=.shadow.fired and
           (if ($name|contains("magma-list-pair")) then (.shadow.paired>0 and .shadow.four>0) else true end)
        then {name:$name,sha256:$digest}+. else error("reduction") end' "$tmp/report" >> "$tmp/rows"
done
jq -sec 'if length==5 and (map(.sha256)|unique|length)==5 then
    {v:1,official:false,serial:true,cases:.,chains:map(.shadow.chains)|add,identical:map(.shadow.identical)|add,
     forwarded:map(.shadow.forwarded)|add,forced:map(.shadow.forced)|add,replayed:map(.shadow.replayed)|add,
     fired:map(.shadow.fired)|add,
    compared:map(.shadow.compared)|add,nested:map(.shadow.nested)|add,single:map(.shadow.single)|add,
     paired:map(.shadow.paired)|add,four:map(.shadow.four)|add,split:map(.shadow.split)|add} +
     (if .[0].shadow|has("reused") then {reused:map(.shadow.reused)|add,exact:map(.shadow.exact)|add} else {} end) +
     (if .[0].shadow|has("planned") then {planned:map(.shadow.planned)|add,checked:map(.shadow.checked)|add} else {} end)
    + (if .[0].shadow|has("segments") then {segments:map(.shadow.segments)|add,
        skipped_steps:map(.shadow.skipped_steps)|add,replayed_steps:map(.shadow.replayed_steps)|add} else {} end)
    + (if .[0].shadow|has("composed") then {composed:map(.shadow.composed)|add,restored:map(.shadow.restored)|add} else {} end)
    + (if .[0].shadow|has("grouped") then {grouped:map(.shadow.grouped)|add,
        paths:map(.shadow.paths)|add,path_steps:map(.shadow.path_steps)|add,
        path_replays:map(.shadow.path_replays)|add} else {} end)
    else error("coverage") end' "$tmp/rows"
