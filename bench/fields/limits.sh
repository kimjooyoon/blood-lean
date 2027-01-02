#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
export LC_ALL=C
ulimit -s 65520
profile=fields
. bench/scratch/profile.sh
tmp=$(mktemp -d "$out/limits.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
kit=$PWD/.tools/blood/blood
stage=$tmp/check
mkdir "$stage"
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
src=bench/fields
git apply --directory="$stage" -p1 bench/relay/weights.patch
cp bench/relay/weights.blood "$stage/vendor/leaner/src/"
cp bench/relay/weigh_main.blood "$src/counts.blood" "$stage/src/"
file=$stage/vendor/leaner/src/hc.blood
cp "$file" "$tmp/base"
for entry in QUICK:150_000 MAX:1_500_000 PATIENT:60_000_000; do
    grep -Fxq "const HC_${entry%:*}_STEPS: u64 = ${entry#*:}" "$tmp/base"
done
for test in base quick careful; do
    case $test in
        base) ;;
        quick) sed 's/h.attempt(env, decl, HC_QUICK_STEPS)/h.attempt(env, decl, 6_500_000)/' "$tmp/base" > "$file" ;;
        careful) sed 's/h.attempt(env, decl, HC_MAX_STEPS)/h.attempt(env, decl, 6_500_000)/' "$tmp/base" > "$file" ;;
    esac
    if [[ $test != base ]]; then test "$(grep -c 'h.attempt(env, decl, 6_500_000)' "$file")" = 1; fi
    (cd "$stage" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o "$test") >&2
done
jq -r '.inputs[]|[.module,.sha256,.after.declarations,(".build/wtn/"+.module+".ndjson")]|@tsv' "$src/weights.json" > "$tmp/files"
jq -r '.rows[]|[.[0],.[1],.[2],(".build/arena-2027-01-01/good/perf/"+.[0]+".ndjson")]|@tsv' "$src/replay.json" >> "$tmp/files"
while read -r key digest decls path_in; do
    printf '%s  %s\n' "$digest" "$path_in" | shasum -a 256 -s -c
    for test in base quick careful; do "$stage/$test" "$path_in" > "$tmp/$test.json"; done
    jq -sce --arg key "$key" --argjson decls "$decls" '
      if length!=3 or any(.[];.declarations!=$decls or .fallback!=0 or (.ticks==0 and .nodes!=0)) or
         (map(.ticks==0)|unique|length)!=1 then error("limits_scope:"+$key)
      else {name:$key,ticks:map(.ticks),nodes:map(.nodes),retries:map(.retries)} end' "$tmp"/{base,quick,careful}.json >> "$tmp/rows"
done < "$tmp/files"
jq -sce --slurpfile wtn "$src/weights.json" '
    def totals($key): [range(3) as $i|map(.[$key][$i])|add];
    if length!=46 or (map(.name)|unique|length)!=46 then error("limits_inputs") else . end |
    . as $rows | if any(range(2); . as $i |
        $wtn[0].inputs[$i] as $w | $rows[$i] as $r |
        $w.module!=$r.name or $w.after.ticks!=$r.ticks[0] or $w.after.nodes!=$r.nodes[0])
    then error("limits_wtn") else
    {official:false,adopted:false,timing:false,unit:"Hc.step_on calls",max_depth:16384,
     columns:["quick","careful","patient"],budgets:[[150000,1500000,60000000],[6500000,1500000,60000000],[150000,6500000,60000000]],
     n:length,ticks:totals("ticks"),nodes:totals("nodes"),retries:totals("retries"),rows:.} end' "$tmp/rows"
