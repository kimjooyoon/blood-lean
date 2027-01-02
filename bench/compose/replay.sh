#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
export LC_ALL=C
case ${1:-compose} in
    compose) out=.build/compose; tool=$out/lab-trial ;;
    prefilter) out=.build/prefilter; tool=$out/smoke ;;
    *) exit 2 ;;
esac
tmp=$(mktemp -d "$out/replay.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for f in .build/arena-2027-01-01/good/perf/*.ndjson; do
    name=$(basename "$f" .ndjson)
    digest=$(shasum -a 256 "$f" | cut -d' ' -f1)
    "$tool" branches "$f" --serial > "$tmp/check"
    jq -ec --arg name "$name" --arg digest "$digest" '
      .shadow as $s |
      if .declarations>0 and $s.composed==$s.restored and $s.fired==$s.compared and
        $s.projected==$s.confirmed and $s.forced==$s.replayed and $s.planned==$s.checked and
        $s.chains==$s.identical and $s.reused==$s.exact and $s.skipped_steps==$s.replayed_steps and
        ($name!="ite-taken-branch" or $s.projected>10000)
      then [$name,$digest,.declarations,$s.composed,$s.restored,$s.projected,$s.confirmed,$s.fired,
        $s.compared,.eager.fallback,.lazy.fallback,$s.fallback] else error("replay") end' "$tmp/check" >> "$tmp/rows"
done
jq -sec 'if length==44 and (map(.[0])|unique|length)==44 and (map(.[1])|unique|length)==44
   and (map(.[3])|add)>240000 then {
    scope:"good/perf",official:false,n:length,active:map(select(.[3]>0))|length,
    columns:["case","sha256","decls","composed","restored","projected","confirmed","fired","compared",
        "eager_fallback","lazy_fallback","shadow_fallback"],
    totals:[range(2;12) as $i | map(.[$i])|add],rows:.} else error("coverage") end' "$tmp/rows"
