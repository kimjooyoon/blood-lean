#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-pipe}
case "$profile" in
    pipe) tag=fold; query=fold-speed ;;
    burst) tag=burst; query=burst-speed ;;
    nested) tag=nested; query=nested-speed ;;
    apart) tag=apart; query=apart-speed ;;
    route) tag=route; query=route-speed ;;
    *) exit 2 ;;
esac
bin=$PWD/.build/$profile/blood-lean
tmp=$(mktemp -d .build/$profile/pages.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash "bench/$profile/pages.sh" > "$tmp/built"
cmp "$tmp/built" "bench/$profile/pages.blood"
bash "bench/$profile/pages.sh" json > "$tmp/index"
head -2 agent/messages.ndjson > "$tmp/hello"
mkdir "$tmp/empty"
(
    cd "$tmp/empty"
    "$bin" graph root | jq -e --arg tag "$tag" '.edges.agent|index($tag)!=null' >/dev/null
    jq -r '.[].id' ../index | while read -r id; do "$bin" graph "$id"; done > ../cli
    jq -cn --slurpfile pages ../index --arg tag "$tag" '
        ($pages[0]+[{id:($tag+"-none")}])|to_entries[]|
        {jsonrpc:"2.0",id:(.key+1),method:"tools/call",params:{name:"graph",arguments:{node:.value.id}}}' > ../calls
    cat ../hello ../calls | "$bin" mcp > ../reply
    rc=0
    "$bin" graph "$tag-none" > ../failure || rc=$?
    test "$rc" = 2
)
jq -sce --arg tag "$tag" --arg query "$query" --slurpfile pages "$tmp/index" --slurpfile unknown "$tmp/failure" --slurpfile cli "$tmp/cli" \
    --rawfile calls "$tmp/calls" --rawfile reply "$tmp/reply" --rawfile stdout "$tmp/cli" '
    def size: utf8bytelength+1;
    ($pages[0]|map(.body)) as $data | ($pages[0]|map(.id)) as $keys |
    ($keys|index($query)) as $i |
    def sum3($raw;$first): ($raw|split("\n")|.[$first:$first+3]|map(size)|add);
    def lengths($array;$offset;$ks):
        [$ks[]|. as $key|($keys|index($key)) as $at|
         if $at==null then error("graph_lookup") else ($array|split("\n")|.[$at+$offset]|size) end]|add;
    def transfer($ks):
        {queries:$ks,calls:($ks|length),cli_bytes:lengths($stdout;0;$ks),
          mcp_request_bytes:lengths($calls;0;$ks),mcp_reply_bytes:lengths($reply;1;$ks)};
    (if $tag=="route" then
        transfer(["route-linux","route-target","route-history"]) as $before |
        transfer(["route-score"]) as $after |
        {score:{before:$before,after:$after,metric:"utf8",includes_handshake:false}}
     elif $tag=="burst" then {separate:{calls:3,cli_bytes:sum3($stdout;1),
        mcp_request_bytes:sum3($calls;1),mcp_reply_bytes:sum3($reply;2)}}
     elif ($tag=="nested" or $tag=="apart") then
        ($keys|index($tag+"-linux")) as $n |
        {arena:{query:$keys[$n],cli_bytes:($stdout|split("\n")|.[$n]|size),
           mcp_request_bytes:($calls|split("\n")|.[$n]|size),mcp_reply_bytes:($reply|split("\n")|.[$n+1]|size)}}
     else {} end) as $group |
    if $i==null or ($tag=="burst" and
        (($data|map(select(.query==$query))|map(.cli_bytes))!=[($stdout|split("\n")|.[$i]|size)] or
         $data[6].separate.cli_bytes!=$group.separate.cli_bytes or
         $keys[1:4]!=["burst-fifo","burst-stdin","burst-wtn"])) or
        $keys[0]!=$tag or ($keys|unique|length)!=($keys|length) or $data[0].next!=$keys[1:] or
        $unknown[0]!={error:"unknown_node",next:[$tag]} or $cli!=$data or
        map(.id)!=[range(($data|length)+2)] or (.[1:-1]|any(.result.isError!=false)) or
        .[-1].result.isError!=true or (.[1:]|map(.result.content[0].text|fromjson))!=($data+$unknown)
    then error("graph") else {pages:($keys|length),query:$keys[$i],
        cli_bytes:($stdout|split("\n")|.[$i]|size),mcp_request_bytes:($calls|split("\n")|.[$i]|size),
        mcp_reply_bytes:($reply|split("\n")|.[$i+1]|size),includes_handshake:false}+$group end' "$tmp/reply"
