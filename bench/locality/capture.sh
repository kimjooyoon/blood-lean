#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/locality
bin=.build/locality
scope=$1
mode=$2
case "$scope" in
    public) count=3 ;;
    all) count=5 ;;
    *) exit 2 ;;
esac
case "$mode" in check|run) ;; *) exit 2 ;; esac
tmp=$(mktemp -d "$bin/capture.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
size() { wc -c < "$1" | tr -d ' '; }
"$bin/meter" audit > "$tmp/audit"
jq -e '.partitions == 73812' "$tmp/audit" >/dev/null
jq -r --argjson n "$count" '.[:$n][].module' tests/fixtures/semantics.json > "$tmp/keys"
while IFS= read -r key; do
    "$bin/meter" "$key" > "$tmp/plan"
    jq -c --arg k "$key" '.[] | select(.module==$k)' "$dir/plans.json" > "$tmp/reference"
    cmp "$tmp/plan" "$tmp/reference"
    "$bin/meter" "$key" rows > "$tmp/rows"
    test "$(sha "$tmp/rows")" = "$(jq -r '.plan.digest' "$tmp/plan")"
    "$bin/meter" "$key" reads > "$tmp/reads"
    "$bin/meter" "$key" peak > "$tmp/peak"
    jq -sc 'map(.current.reads)' "$tmp/rows" > "$tmp/vector"
    cmp "$tmp/reads" "$tmp/vector"
    jq -c 'max as $m | {id:index($m), reads:$m}' "$tmp/vector" > "$tmp/result"
    cmp "$tmp/peak" "$tmp/result"
    id=$(jq -r .id "$tmp/peak")
    jq -r '[.plan | (.current,.balanced).cuts[] | .,.-1] | unique[]' "$tmp/plan" > "$tmp/edges"
    total=$(jq -r .decls "$tmp/plan")
    if test "$mode" = check; then
        while IFS= read -r at; do
            if test "$at" -ge 0 && test "$at" -lt "$total"; then
                "$bin/meter" "$key" "$at" > "$tmp/row"
                sed -n "$((at+1))p" "$tmp/rows" > "$tmp/expected"
                cmp "$tmp/row" "$tmp/expected"
            fi
        done < "$tmp/edges"
    fi
    "$bin/meter" "$key" "$id" > "$tmp/row"
    sed -n "$((id+1))p" "$tmp/rows" > "$tmp/expected"
    cmp "$tmp/row" "$tmp/expected"
    jq -sc --slurpfile base "$tmp/plan" -f "$dir/rows.jq" "$tmp/rows" > "$tmp/rebuilt"
    cmp "$tmp/plan" "$tmp/rebuilt"
    sh "$dir/session.sh" "$key" "$tmp" > "$tmp/wire"
    jq -cn --slurpfile wire "$tmp/wire" --arg module "$key" --argjson rows "$(size "$tmp/rows")" \
       --argjson reads "$(size "$tmp/reads")" --argjson peak "$(size "$tmp/peak")" \
       --argjson row "$(size "$tmp/row")" --argjson result "$(cat "$tmp/peak")" \
       '{module:$module,rows:$rows,reads:$reads,peak:$peak,row:$row,result:$result,mcp:$wire[0]}' >> "$tmp/costs"
    if test "$mode" = run; then
        "$bin/race" "$key" "$tmp/plan" >> "$tmp/runs"
    fi
done < "$tmp/keys"
jq -c --argjson n "$count" '.[:$n][]' "$dir/context.json" > "$tmp/ref"
cmp "$tmp/costs" "$tmp/ref"
if test "$mode" = check; then
    jq -sc '{modules:length,bytes:{reads:map(.reads)|add,peak:map(.peak)|add},partitions:73812}' "$tmp/costs"
else
    sh "$dir/pack.sh" "$scope" "$tmp/runs"
fi
