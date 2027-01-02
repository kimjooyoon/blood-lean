#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/congruent
bin=$PWD/$out/blood-lean
tmp=$(mktemp -d "$PWD/$out/wire.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bash bench/congruent/pages.sh > "$tmp/generated"
cmp "$tmp/generated" bench/congruent/pages.blood
bash bench/congruent/pages.sh json > "$tmp/index"
head -2 agent/messages.ndjson > "$tmp/hello"
mkdir "$tmp/empty"
cd "$tmp/empty"
"$bin" graph root | jq -e '.edges.agent|index("congruent")!=null' >/dev/null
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
    $ix["congruent-speed"].body as $s |
    $ix["congruent-remainder"].body as $r |
    $ix["congruent-replay"].body as $a |
    $ix["congruent-status"].body == {
        pr:($ix["congruent-arena"].body|{runs,mathlib,published_rank,correct,labels,matched,eligible,positions,wall_x,work_x,rss_new_over_old}),
        no_local_hits:($ix["congruent-split"].body.others|{n,wall_ns}),
        wtn_local:(($ix["congruent-wtn"].body|{decls,roots,vs_lean,vs_fields:.x,met})+
            ($ix["congruent-wtn-steps"].body.wtn|{ticks,comparison}))} and
    $ix["congruent-result"].body == ($s|{official,order,platform,mac:{n:.mac.n,ns:.mac.ns,other50:$r.ns,peak:.mac.rss},
        wtn:(.wtn|{decls,roots,vs_lean,vs_fields:.x,ns,wins,pairs,met}),mathlib:(.mathlib|{n,ns}),checks:[$a.n,$a.hits,$a.replayed]})' ../index >/dev/null
measure congruent-speed congruent-remainder congruent-replay > ../score
measure congruent-result >> ../score
measure congruent-arena congruent-split congruent-wtn congruent-wtn-steps >> ../score
measure congruent-status >> ../score
jq -sce --slurpfile pages ../index '
    def cuts($n): .[0].calls==$n and .[1].calls==1 and .[1].mcp_bytes<.[0].mcp_bytes and .[1].cli_bytes<.[0].cli_bytes;
    if (.[0:2]|cuts(3)) and (.[2:4]|cuts(4))
    then {unit:"UTF-8",includes_handshake:false,nodes:($pages[0]|length),before:.[0],after:.[1],
        status:{before:.[2],after:.[3]}} else error("wire") end' ../score
