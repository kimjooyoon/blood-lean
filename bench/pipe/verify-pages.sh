#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
bin=$PWD/.build/pipe/blood-lean
tmp=$(mktemp -d .build/pipe/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/pipe/pages.sh > "$tmp/built"
cmp "$tmp/built" bench/pipe/pages.blood
bash bench/pipe/pages.sh json > "$tmp/index"
head -2 agent/messages.ndjson > "$tmp/hello"
mkdir "$tmp/empty"
(
    cd "$tmp/empty"
    "$bin" graph root | jq -e '.edges.agent|index("fold")!=null' >/dev/null
    jq -r '.[].id' ../index | while read -r id; do "$bin" graph "$id"; done > ../cli
    jq -cn --slurpfile pages ../index '
        ($pages[0]+[{id:"fold-none"}])|to_entries[]|
        {jsonrpc:"2.0",id:(.key+1),method:"tools/call",params:{name:"graph",arguments:{node:.value.id}}}' > ../calls
    cat ../hello ../calls | "$bin" mcp > ../reply
    rc=0
    "$bin" graph fold-none > ../failure || rc=$?
    test "$rc" = 2
)
jq -sce --slurpfile pages "$tmp/index" --slurpfile unknown "$tmp/failure" --slurpfile cli "$tmp/cli" \
    --rawfile calls "$tmp/calls" --rawfile reply "$tmp/reply" --rawfile stdout "$tmp/cli" '
    def size: utf8bytelength+1;
    ($pages[0]|map(.body)) as $data | ($pages[0]|map(.id)) as $keys |
    ($keys|index("fold-speed")) as $i |
    if ($keys|unique|length)!=($keys|length) or $data[0].next!=$keys[1:] or
        $unknown[0]!={error:"unknown_node",next:["fold"]} or $cli!=$data or
        map(.id)!=[range(($data|length)+2)] or (.[1:-1]|any(.result.isError!=false)) or
        .[-1].result.isError!=true or (.[1:]|map(.result.content[0].text|fromjson))!=($data+$unknown)
    then error("graph") else {pages:($keys|length),query:$keys[$i],
        cli_bytes:($stdout|split("\n")|.[$i]|size),mcp_request_bytes:($calls|split("\n")|.[$i]|size),
        mcp_reply_bytes:($reply|split("\n")|.[$i+1]|size),includes_handshake:false} end' "$tmp/reply"
