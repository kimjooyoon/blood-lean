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
jq -e 'INDEX(.id) as $ix |
    $ix["frontier-target"].body as $t |
    $ix["frontier-gap"].body as $g |
    $ix["frontier-arena"].body == ($ix["frontier-linux"].body | del(.next) + {
        candidates:$t.candidates,complete:$t.complete,fresh_complete:$t.fresh_complete,
        mathlib:$g.mathlib,cpu_ns:$ix["frontier-rates"].body.cpu_ns,
        positions:{instructions:$t.instructions.position,wall_ns:$t.wall_ns.position,peak_bytes:$t.peak_bytes.position},
        wall_peer:$g.order[1],peer_same_run:$g.same_run,need_ns:$g.must_save_ns,
        next:["frontier-target","frontier-gap","frontier-peers-1"]})' ../index >/dev/null
measure frontier-linux frontier-target frontier-rates frontier-gap >> ../score
measure frontier-arena >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["frontier-allocation"].body as $a |
    $ix["frontier-trial"].body as $s |
    $ix["frontier-ownership"].body as $d |
    $ix["frontier-retention"].body == {
        order:$s.order,submitted:$s.submitted,fixed_repeats:$a.repeats,minimum:$a.bound,
        kernel_roots_ns:$s.wtn.ns,wins:$s.wtn.wins,pairs:$s.wtn.pairs,peak_process_bytes:$s.wtn.peak_process_bytes,
        performance_cases:$s.mac.matched,local_ns:$s.mac.ns,mathlib:$s.mac.mathlib,
        observed:{samples:$d.captures,repeats:$d.repeats[:2],fills:$d.fills[:2],peak_wins:$d.wins.peak},
        next:["frontier-ownership","frontier-allocation","frontier-capacity","frontier-trial","frontier-replay"]}' ../index >/dev/null
measure frontier-allocation frontier-trial frontier-ownership >> ../score
measure frontier-retention >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["frontier-partition"].body as $p |
    $ix["frontier-hot"].body as $h |
    $ix["frontier-projection"].body as $s |
    $ix["frontier-sharing"].body == (($p|{profile,workers,runs,decls,roots,timing}) + {
        applications:$p.summary.calls,syntax:$p.summary.syntactic_repeats,matching:$p.summary.projected_repeats,
        changed_values:$p.summary.values,unit:"calls incl retries",measured_hits:$s.measured_hits,
        top:[$h.modules[]|[.module,.heads[0][0],.steps[0][0]]],
        next:["frontier-partition","frontier-hot","frontier-operations","frontier-projection"]})' ../index >/dev/null
measure frontier-partition frontier-hot frontier-projection >> ../score
measure frontier-sharing >> ../score
jq -sce --slurpfile pages ../index '
    def saves($n): .[0].calls==$n and .[1].calls==1 and .[1].mcp_bytes<.[0].mcp_bytes and .[1].cli_bytes<.[0].cli_bytes;
    if (.[0:2]|saves(3)) and (.[2:4]|saves(4)) and (.[4:6]|saves(3)) and (.[6:8]|saves(3))
    then {unit:"UTF-8",includes_handshake:false,cli:"stdout with LF",mcp:"request and reply with LF",
        nodes:($pages[0]|length),before:.[0],after:.[1],arena:{before:.[2],after:.[3]},retention:{before:.[4],after:.[5]},sharing:{before:.[6],after:.[7]}}
    else error("wire") end' ../score
