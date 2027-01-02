#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-apart}
case "$profile" in apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
tmp=$(mktemp -d "$out/audit.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
archive=.build/arena-2027-01-01
sed "s|^|$archive/|" "$archive/list" > "$tmp/inputs"
rev=$(jq -er .revision bench/arena/replay-merged.json)
for key in bad-prelude/forged-list-utf8encode-false bugs/let-slot-retry; do
    name=${key##*/}
    file=.build/arena-439/$name.ndjson
    if ! test -f "$file"; then
        file="$tmp/$name.ndjson"
        curl -qfsSL --retry 2 --max-time 30 --max-filesize 131072 \
            "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$rev/tests/$key.ndjson" -o "$file"
    fi
    digest=$(jq -er --arg id "$name" '.added[] |select(.file|endswith($id))|.sha256' bench/arena/replay-merged.json)
    printf '%s  %s\n' "$digest" "$file" | shasum -a 256 -c -s
    printf '%s\n' "$file" >> "$tmp/inputs"
done
xargs -n 40 "$out/shadow" < "$tmp/inputs" > "$tmp/pairs"
jq -sec --rawfile inputs "$tmp/inputs" '
    def good: .path|contains("/good/");
    def clash: .primary=="NumeralClash" or .primary=="NeutralClash";
    if length!=495 or (map(.path)|unique|length)!=495 or
       map(.path)!=($inputs|split("\n")|map(select(length>0))) or
       any(.[];(.primary=="accept")!=good or
               (if clash then .reference!="TypeMismatch" else .reference!="" end))
    then error("apart_verdict") else
    {v:1,official:false,files:length,accept:(map(select(good))|length),
     reject:(map(select(good|not))|length),
     compared:map(select(clash)|{file:(.path|split("/")|last),primary,reference})|sort_by(.file)} |
    if (.compared|map(.primary)|sort|group_by(.)|map([.[0],length]))!=
        [["NeutralClash",1],["NumeralClash",12]]
    then error("apart_coverage") else . end end' "$tmp/pairs"
