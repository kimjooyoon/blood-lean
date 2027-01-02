#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/apart
out=.build/apart
tmp=$(mktemp -d "$out/pages.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for name in ci second; do
    "$out/measure" table "$src/$name.json" all > "$tmp/$name"
    cmp "$tmp/$name" "$src/$name.tsv"
done
cat "$src/ci.json" "$src/second.json" > "$tmp/raw"
"$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" total > "$tmp/wtn"
"$out/measure" kernel pool "$src/kernel.json" "$src/repeat.json" all > "$tmp/modules"
jq -sce --rawfile a "$tmp/ci" --rawfile b "$tmp/second" --rawfile modules "$tmp/modules" \
    --rawfile raw "$tmp/raw" -f "$src/pages.jq" "$src/ci.json" "$src/second.json" "$tmp/wtn" \
    "$src/audit.json" "$src/stream.json" "$src/controls.json" "$src/transport.json" bench/nested/target.json > "$tmp/index"
jq -sce --rawfile table "$src/peers.tsv" --rawfile history "$src/history.tsv" --rawfile cpu "$src/linux-cpu.tsv" \
    -f bench/nested/arena.jq "$src/linux.json" "$src/labels.json" "$src/target.json" "$src/peak.json" "$src/rates.json" > "$tmp/linux"
jq -sce --slurpfile trial bench/route/summary.json '
    def localize: sub("^nested-";"apart-");
    .[0]+(.[1]|map(.id|=localize |
        if (.body.next|type)=="array" then .body.next|=map(localize)
        elif (.body.next|type)=="string" then .body.next|=localize else . end)) |
    .+[{id:"apart-route",body:$trial[0]}] | .[0].body.next=map(.id)[1:]|
    if any(.[];.body|tojson|utf8bytelength>=1024) then error("node_bytes") else . end' \
    "$tmp/index" "$tmp/linux" > "$tmp/combined"
mv "$tmp/combined" "$tmp/index"
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn apart_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["apart"]}"#,' '    }' '}'
