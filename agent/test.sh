#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
bin=.build/agent/blood-lean
tmp=$(mktemp -d .build/agent/wire.XXXXXXXX)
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
printf '%s\n' '{"cli":2,"cli_reject":6,"mcp":14,"unbound":true}'
