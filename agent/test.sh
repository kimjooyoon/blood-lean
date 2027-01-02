#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
profile=${1:-agent}
case "$profile" in agent|stream|admission|quotient|redex|fold|pipe|burst|nested|apart|route) ;; *) exit 2 ;; esac
bin=.build/$profile/blood-lean
tmp=$(mktemp -d ".build/$profile/wire.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/gold"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/gold" | shasum -a 256 -c -s
"$bin" transfers "$tmp/gold" Golden.beta Golden.record Golden.sigma > "$tmp/cli"
"$bin" transfers "$tmp/gold" --scope Golden > "$tmp/scope"
"$bin" graph transfers | jq -e '.limit==256 and .mcp.name=="transfers"' >/dev/null
cp agent/messages.ndjson "$tmp/requests"
jq -cn '{jsonrpc:"2.0",id:13,method:"tools/call",params:{name:"transfers",arguments:{roots:[range(257)|"Golden.t"+tostring]}}}' >> "$tmp/requests"
"$bin" mcp "$tmp/gold" < "$tmp/requests" > "$tmp/out"
jq -se --slurpfile cli "$tmp/cli" --slurpfile scope "$tmp/scope" '
    def value: .result.content[0].text|fromjson;
    ([.[].id]==[range(14)]) and
    (.[1].result.tools | map(.name) | contains(["transfers","replay"])) and
    (.[2] | (.result.isError==false) and value==$cli[0] and
        (value | .n==3 and .decls==2330 and .inferences==3 and .hex=="1b1")) and
    (.[7] | value==$scope[0] and (value | (.roots|length)==.n and .n>10)) and
    (.[12]|value==$cli[0]) and
    ([.[3],.[5],.[6],.[10]] | all(.[]; .result.isError and (value|has("error") and (has("n")|not)))) and
    ([.[4],.[8],.[9],.[11],.[13]] | all(.[]; .error.code == -32602))
' "$tmp/out" >/dev/null
head -4 "$tmp/requests" | "$bin" mcp > "$tmp/unloaded"
jq -se '(.[1].result.tools|map(.name)|index("transfers"))==null and .[2].error.code == -32602' "$tmp/unloaded" >/dev/null
bad() {
    rc=0
    "$bin" transfers "$@" > "$tmp/err" || rc=$?
    test "$rc" != 0
    jq -e 'has("error") or .status=="rejected" or .status=="unknown"' "$tmp/err" >/dev/null
}
bad "$tmp/gold" Golden.beta Golden.beta
bad "$tmp/gold" --scope Missing
bad "$tmp/gold" --scope
bad "$tmp/gold" Nat
bad "$tmp/gold" Golden.beta Golden.missing
printf '%s\n' '{"ie":1,"const":{}}' > "$tmp/bad"
bad "$tmp/bad" Golden.beta
"$bin" mcp "$tmp/gold" <bench/rows/agent.ndjson | jq -sc 'map(select(.id!=1))' >"$tmp/new"
.build/blood-lean mcp "$tmp/gold" <bench/rows/agent.ndjson | jq -sc 'map(select(.id!=1))' >"$tmp/old"
cmp "$tmp/old" "$tmp/new"
jq -nc --arg gold "$tmp/gold" '[{reference:$gold,candidate:$gold,roots:["Golden.beta","Golden.record","Golden.sigma"]},
    {reference:$gold,candidate:$gold,roots:["Golden.beta"]}]' > "$tmp/spec"
"$bin" transfers-set "$tmp/spec" > "$tmp/matrix"
jq -e --slurpfile cli "$tmp/cli" 'length==2 and .[0]==$cli[0] and .[1].n==1 and .[1].flip==[]' "$tmp/matrix" >/dev/null
head -3 agent/messages.ndjson > "$tmp/frames"
jq -nc '[{},{"pair":1},{"pair":0,"side":"candidate"},{"pair":2},{"side":"x"},{"root":"x"},{"pair":-1},{"pair":"0"},{"side":null}] |
    to_entries[] | {jsonrpc:"2.0",id:(.key+2),method:"tools/call",params:{name:"transfers_set",arguments:.value}}' >> "$tmp/frames"
printf '%s\n' '{"jsonrpc":"2.0","id":11,"method":"tools/call","params":{"name":"transfers_set","arguments":{"pair":1,"pair":0}}}' >> "$tmp/frames"
"$bin" mcp-set "$tmp/spec" <"$tmp/frames" >"$tmp/bound"
jq -se --slurpfile m "$tmp/matrix" '
    def value: .result.content[0].text|fromjson;
    ([.[].id]==[range(12)]) and
    (.[1].result.tools|map(.name)|contains(["transfers_set","compare_set"])) and
    (.[2]|value==$m[0]) and (.[3]|value==[$m[0][1]]) and (.[4]|value==[$m[0][0]]) and
    (.[5:] | all(.[]; .error.code == -32602))' "$tmp/bound" >/dev/null
jq -c '.[1].roots=["Golden.missing"]' "$tmp/spec" >"$tmp/missing"
rc=0
"$bin" transfers-set "$tmp/missing" >"$tmp/closed" || rc=$?
test "$rc" = 2
jq -e '.=={pair:1,result:{error:"missing_theorem"}}' "$tmp/closed" >/dev/null
"$bin" mcp "$tmp/gold" <"$tmp/frames" >"$tmp/unbound"
jq -se '(.[1].result.tools|map(.name)|index("transfers_set"))==null and .[2].error.code==-32602' "$tmp/unbound" >/dev/null
sed 's/"str":"beta"/"str":"renamedBeta"/g' "$tmp/gold" >"$tmp/renamed"
"$bin" transfers "$tmp/renamed" Golden.renamedBeta > "$tmp/renamed-grid"
jq -c --arg moved "$tmp/renamed" '.[0].candidate=$moved' "$tmp/spec" >"$tmp/sides"
head -6 "$tmp/frames" | "$bin" mcp-set "$tmp/sides" > "$tmp/by-side"
jq -se --slurpfile m "$tmp/matrix" '
    def value: .result.content[0].text|fromjson;
    (.[2]|value==$m[0]) and (.[3]|value==[$m[0][1]]) and
    (.[4]| .result.isError and value=={pair:0,result:{error:"missing_theorem"}})' "$tmp/by-side" >/dev/null
cp "$tmp/gold" "$tmp/Golden.ndjson"
head -4 "$tmp/frames" | "$bin" mcp-scope "$tmp" "$tmp" Golden > "$tmp/byscope"
jq -se --slurpfile s "$tmp/scope" '
    (.[2].result.content[0].text|fromjson) == [$s[0]|del(.roots)]' "$tmp/byscope" >/dev/null
printf '%s\n' '{"cli":4,"cli_reject":7,"mcp":14,"mcp_set":12,"side":true,"scope":true,"unbound":true}'
