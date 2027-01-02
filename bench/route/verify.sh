#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/route
out=.build/route
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
shasum -a 256 -c -s "$src/input.sha256"
for f in ci second; do
    "$out/measure" table "$src/$f.json" all > "$tmp/$f"
    cmp "$tmp/$f" "$src/$f.tsv"
done
"$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" total > "$tmp/wtn"
jq -sce --slurpfile old bench/apart/ci.json --slurpfile previous bench/apart/kernel.json \
    --slurpfile streams bench/apart/stream.json --slurpfile controls bench/apart/controls.json \
    --slurpfile transport bench/apart/transport.json --rawfile first "$tmp/ci" --rawfile second "$tmp/second" '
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
       ($audit.cases|length)!=5 or $audit.fired!=$audit.compared or $audit.paired==0 or $audit.four==0 or
       any($audit.cases[];.shadow.fired!=.shadow.compared or .shadow.projected!=.shadow.confirmed or
          .shadow.fallback!=0 or .eager.fallback!=0 or .lazy.fallback!=0) or
       any(["fired","compared","split","paired","four","nested","single"][];. as $key|
          $audit[$key]!=($audit.cases|map(.shadow[$key])|add))
    then error("route_scope") else
    {profile:"route",official:false,order:["apart","route"],batches:2,mac:($tab|batch("total")),
     accept:($tab|batch("accepted")),reject:($tab|batch("rejected")),
     wtn:{decls:$w.decls,roots:$w.roots,runs:$w.runs,ns:[$w.apart_ns,$w.trial_ns],
       x:($w.vs_apart|round4),lean_ns:$w.lean_ns,vs_lean:($w.vsLean|round4),goal_x:$w.goal_x,met:$w.meets_target},
     audit:($audit|del(.cases,.v,.official,.serial)),make:"verify-route"} end' \
    "$src/ci.json" "$src/second.json" "$src/kernel.json" "$src/repeat.json" "$tmp/wtn" \
    "$src/audit.json" "$src/stream.json" "$src/controls.json" "$src/transport.json" > "$tmp/result"
if [[ ${1:-} == summary ]]; then cat "$tmp/result"; else cmp "$tmp/result" "$src/summary.json"; fi
