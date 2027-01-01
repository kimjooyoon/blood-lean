#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/rows/agent.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/input"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/input" | shasum -a 256 -c -s
for exe in .build/blood-lean .build/rows/cli; do
    "$exe" replay "$tmp/input" Golden.beta > "$tmp/${exe##*/}.replay"
    "$exe" mcp "$tmp/input" < bench/rows/agent.ndjson > "$tmp/${exe##*/}.mcp"
done
cmp "$tmp/blood-lean.replay" "$tmp/cli.replay"
cmp "$tmp/blood-lean.mcp" "$tmp/cli.mcp"
jq -se --slurpfile replay "$tmp/cli.replay" '
    def payload: .result.content[0].text | fromjson;
    ([.[].id]==[0,1,2,3,4]) and
    (.[1].result.tools | map(.name) | contains(["replay","defeq"])) and
    (.[2] | .result.isError==false and payload==$replay[0] and
        (payload | .checked==2330 and .roots==["Golden.beta"] and .status=="verified")) and
    (.[3] | .result.isError and (payload | .code=="missing_theorem")) and
    (.[4] | .result.isError and (payload | .code=="not_defeq" and .verdicts=="10"))
' "$tmp/cli.mcp" >/dev/null
jq -cn --argjson request "$(wc -c <bench/rows/agent.ndjson)" --argjson reply "$(wc -c <"$tmp/cli.mcp")" \
    '{requests:5,notifications:1,replies:5,request_bytes:$request,reply_bytes:$reply,unchanged:true}'
