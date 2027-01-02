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
if [[ ${1:-} == json ]]; then cat "$tmp/index"; exit 0; fi
printf 'namespace blood_lean\n\nfn apart_node(key: str) -> str {\n    match key {\n'
jq -r '.[]|"        "+(.id|tojson)+" => r#\""+(.body|tojson)+"\"#,"' "$tmp/index"
printf '%s\n' '        _ => r#"{"error":"unknown_node","next":["apart"]}"#,' '    }' '}'
