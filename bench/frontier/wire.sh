#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/frontier
bin=$PWD/$out/blood-lean
tmp=$(mktemp -d "$PWD/$out/wire.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bash bench/frontier/pages.sh > "$tmp/generated"
cmp "$tmp/generated" bench/frontier/pages.blood
bash bench/frontier/pages.sh json > "$tmp/index"
head -2 agent/messages.ndjson > "$tmp/hello"
mkdir "$tmp/empty"
cd "$tmp/empty"
"$bin" graph root | jq -e '.edges.agent|index("frontier")!=null' >/dev/null
jq -e '([.[].id]|unique|length)==length and .[0].body.next==map(.id)[1:]' ../index >/dev/null
jq -r '.[].id' ../index | while read -r key; do "$bin" graph "$key"; done > ../cli
jq -cs --slurpfile pages ../index 'if .==($pages[0] | map(.body)) then true else error("cli") end' ../cli >/dev/null
measure() {
    jq -cn --args '$ARGS.positional|to_entries[]|{jsonrpc:"2.0",id:(.key+1),method:"tools/call",
        params:{name:"graph",arguments:{node:.value}}}' "$@" > ../requests
    cat ../hello ../requests | "$bin" mcp | tail -n +2 > ../replies
    jq -sce --slurpfile req ../requests --slurpfile pages ../index --rawfile cli ../cli \
        --rawfile input ../requests --rawfile output ../replies '
        ($req|map(.params.arguments.node)) as $keys |
        ($pages[0]|map(.id)) as $ids |
        if map(.id)!=($req|map(.id)) or any(.[];.result.isError!=false) or
            map(.result.content[0].text|fromjson)!=[$keys[] as $k|$pages[0][$ids|index($k)].body]
        then error("graph") else
          {calls:length,queries:$keys,cli_bytes:([$keys[] as $k|($cli|split("\n"))[$ids|index($k)]|utf8bytelength+1]|add),
           request_bytes:($input|utf8bytelength),reply_bytes:($output|utf8bytelength),mcp_bytes:(($input+$output)|utf8bytelength)}
        end' ../replies
}
measure $(jq -r '.[].id' ../index) >/dev/null
jq -e 'INDEX(.id) as $ix |
    $ix["frontier-speed"].body as $s |
    $ix["frontier-audit"].body as $a |
    $ix["frontier-clock"].body as $c |
    $ix["frontier-status"].body == {
        official:$s.official,order:$s.order,mac:$s.mac,wtn:($s.wtn|{decls,roots,ns,vs_lean,wins,pairs,met}),
        mathlib:$s.mathlib,synthetic:$a.synthetic,tests:($a.repeats*($a.per_pass.accepted+$a.per_pass.rejected)),
        worker_share:($c.rows|map(.share))}' ../index >/dev/null
measure frontier-speed frontier-audit frontier-clock > ../score
measure frontier-status >> ../score
jq -sce --slurpfile pages ../index '
    if .[0].calls==3 and .[1].calls==1 and .[1].mcp_bytes<.[0].mcp_bytes and .[1].cli_bytes<.[0].cli_bytes
    then {unit:"UTF-8",includes_handshake:false,cli:"stdout with LF",mcp:"request and reply with LF",
        nodes:($pages[0]|length),before:.[0],after:.[1]}
    else error("wire") end' ../score
