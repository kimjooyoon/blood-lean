#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-relay}
case "$profile" in relay|pivot|witness|trail|compose|fields) ;; *) exit 2 ;; esac
p=bench/$profile
bin=.build/$profile/lab-trial
tmp=$(mktemp -d .build/$profile/trace.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
digest=$(shasum -a 256 "$bin"|cut -d' ' -f1)
for key in Chain Budget; do
    file=.build/wtn/$key.ndjson
    hash=$(shasum -a 256 "$file"|cut -d' ' -f1)
    count=$(jq -er --arg key "$key" --arg hash "$hash" '.inputs[]|select(.module==$key and .sha256==$hash)|.after.declarations' "$p/weights.json")
    "$bin" workers "$file" 8 --raw | jq -ce --arg name "$key" --arg hash "$hash" --argjson count "$count" '
        if length==7 and all(.[]; (.lanes|length)==8 and (.lanes|map(.decls)|add)==$count and
            all(.lanes[]; .fallback==0 and .slowest_ns<=.work_ns and .slowest_id<$count)) then
            {module:$name,sha256:$hash,probes:map((.lanes|max_by(.slowest_ns)) as $slow|
                [$slow.slowest_id,$slow.slowest_ns,.kernel_ns])}
        else error("trace") end' >> "$tmp/rows"
    test "$(shasum -a 256 "$file"|cut -d' ' -f1)" = "$hash"
done
test "$(shasum -a 256 "$bin"|cut -d' ' -f1)" = "$digest"
jq -sce --arg bin "$digest" '{scope:"parallel trace",binary:$bin,workers:8,warmup:1,
    columns:["slowest_id","slowest_ns","traced_kernel_ns"],inputs:.}' "$tmp/rows"
