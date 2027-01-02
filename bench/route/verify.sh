#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-route}
case "$profile" in
    route) parent=apart ;;
    relay) parent=route ;;
    pivot) parent=relay ;;
    witness) parent=pivot ;;
    trail) parent=witness ;;
    compose) parent=trail ;;
    fields) parent=compose ;;
    *) exit 2 ;;
esac
src=bench/$profile
out=.build/$profile
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
shasum -a 256 -c -s "$src/input.sha256"
for f in ci second; do
    "$out/measure" table "$src/$f.json" all > "$tmp/$f"
    cmp "$tmp/$f" "$src/$f.tsv"
done
"$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" total > "$tmp/wtn"
jq -sce --arg profile "$profile" --arg parent "$parent" --slurpfile old bench/$parent/ci.json --slurpfile previous bench/$parent/kernel.json \
    --slurpfile streams bench/$parent/stream.json --slurpfile controls bench/$parent/controls.json \
    --slurpfile transport bench/$parent/transport.json --rawfile first "$tmp/ci" --rawfile second "$tmp/second" '
    def tsv: split("\n")|.[1:]|map(select(length>0)|split("\t"));
    def value($idx): map(.[$idx]|tonumber);
    def mean($idx): value($idx)|add/length|round;
    def pair($idx): [mean($idx),mean($idx+1)];
    def round4: .*10000|round/10000;
    def batch($name): map(map(select(.[0]==$name)) | if length!=1 then error("batch") else .[0] end) |
        {n:(.[0][1]|tonumber),ns:pair(2),x:(mean(2)/mean(3)|round4),instructions:pair(5),
         rss:[(value(8)|max),(value(9)|max)]};
    . as [$a,$b,$k,$r,$w,$audit,$lib,$c,$t] |
    ([$first,$second]|map(tsv)) as $tab |
    if ($a|del(.cases))!=($b|del(.cases)) or $a.cases==$b.cases or $a.control!=$old[0].candidate or
       $a.source!=$k.source or $k.source!=$r.source or $k.patch!=$r.patch or $a.patch!=$k.patch or
       $k.binaries!=$r.binaries or $k.binaries[2]!=$previous[0].binaries[3] or
       $w.runs!=224 or $w.roots!=24 or $w.decls!=3525 or $w.goal_x!=10000 or $w.meets_target!=($w.trial_ns<=$w.max_ns) or
       $lib.cases!=$streams[0].cases or $lib.arena!=$a.candidate or
       $c.cases!=$controls[0].cases or $t.cases!=$transport[0].cases or
       (($profile=="compose" or $profile=="fields") and ($audit.composed<200000 or $audit.composed!=$audit.restored or
           any($audit.cases[];.shadow.composed==0 or .shadow.composed!=.shadow.restored))) or
       ($profile=="fields" and ($audit.grouped<481 or $audit.paths<6 or $audit.paths!=$audit.path_replays or
         any($audit.cases[];.shadow.paths!=.shadow.path_replays or .shadow.grouped>.shadow.nested))) or
       ($audit.cases|length)!=5 or $audit.fired!=$audit.compared or $audit.paired==0 or $audit.four==0 or
       any($audit.cases[];.shadow.fired!=.shadow.compared or .shadow.projected!=.shadow.confirmed or
          .shadow.fallback!=0 or .eager.fallback!=0 or .lazy.fallback!=0) or
       (($profile=="trail" or ($profile=="compose" or $profile=="fields")) and ($audit.segments==0 or $audit.skipped_steps<800000 or any($audit.cases[];
          .shadow.skipped_steps!=.shadow.replayed_steps or (.name=="magma-list-deep-n36" and .lazy.nodes>=200000)))) or
       (($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields"))) and ($audit.reused<190000 or any($audit.cases[];
          .shadow.reused!=.shadow.exact or (.name=="magma-list-pair-n21" and .shadow.reused<190000)))) or
       (($profile=="pivot" or ($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields")))) and ($audit.planned<800000 or any($audit.cases[];
          .shadow.planned!=.shadow.checked or (.name=="magma-list-deep-n36" and .shadow.planned<800000)))) or
       (($profile=="relay" or ($profile=="pivot" or ($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields"))))) and any($audit.cases[];
          .shadow.forced!=.shadow.replayed or .shadow.chains!=.shadow.identical or
          .shadow.chains>.shadow.forwarded or .shadow.chains==0 or
          (.name=="magma-list-deep-n36" and .shadow.forced==0))) or
       any((["fired","compared","split","paired","four","nested","single"]+
           (if $profile=="fields" then ["grouped","paths","path_steps","path_replays"] else [] end)+
           (if ($profile=="compose" or $profile=="fields") then ["composed","restored"] else [] end)+
           (if ($profile=="trail" or ($profile=="compose" or $profile=="fields")) then ["segments","skipped_steps","replayed_steps"] else [] end)+
           (if ($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields"))) then ["reused","exact"] else [] end)+
           (if ($profile=="pivot" or ($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields")))) then ["planned","checked"] else [] end)+
           (if $profile=="relay" or ($profile=="pivot" or ($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields")))) then ["chains","identical","forwarded","replayed","forced"] else [] end))[];. as $key|
          $audit[$key]!=($audit.cases|map(.shadow[$key])|add))
    then error("route_scope") else
    {profile:$profile,official:false,order:[$parent,$profile],batches:2,mac:($tab|batch("total")),
     accept:($tab|batch("accepted")),reject:($tab|batch("rejected")),
     wtn:({decls:$w.decls,roots:$w.roots,runs:$w.runs,ns:[$w[$parent+"_ns"],$w.trial_ns],
       x:($w["vs_"+$parent]|round4),lean_ns:$w.lean_ns,vs_lean:($w.vsLean|round4),goal_x:$w.goal_x,met:$w.meets_target} +
        (if ($profile=="pivot" or ($profile=="witness" or ($profile=="trail" or ($profile=="compose" or $profile=="fields")))) then {pairs:$w.pairs,wins:$w.wins,limit_ns:$w.max_ns} else {} end)),
     audit:($audit|del(.cases,.v,.official,.serial)),make:("verify-"+$profile)} end' \
    "$src/ci.json" "$src/second.json" "$src/kernel.json" "$src/repeat.json" "$tmp/wtn" \
    "$src/audit.json" "$src/stream.json" "$src/controls.json" "$src/transport.json" > "$tmp/result"
if [[ ${1:-} == summary ]]; then cat "$tmp/result"; else cmp "$tmp/result" "$src/summary.json"; fi
