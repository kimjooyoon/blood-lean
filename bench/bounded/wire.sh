#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/bounded
bin=$PWD/$out/blood-lean
tmp=$(mktemp -d "$PWD/$out/wire.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bash bench/bounded/pages.sh > "$tmp/generated"
cmp "$tmp/generated" bench/bounded/pages.blood
bash bench/bounded/pages.sh json > "$tmp/index"
head -2 agent/messages.ndjson > "$tmp/hello"
mkdir "$tmp/empty"
cd "$tmp/empty"
"$bin" graph root | jq -e '.edges.agent|index("bounded")!=null' >/dev/null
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
    $ix["bounded-speed"].body as $s |
    $ix["bounded-audit"].body as $a |
    $ix["bounded-mathlib"].body as $l |
    $ix["bounded-status"].body == {
        official:$s.official,order:$s.order,mac:$s.mac,wtn:($s.wtn|{ns,vs_lean,decls,roots,wins,pairs,met}),
        mathlib:($l|{samples_per_binary,mean_wall_ns,max_rss}),local:$s.local,
        mutations:($a|{accepted,rejected}),stopped:$a.fixture.stopped}' ../index >/dev/null
measure bounded-speed bounded-mathlib bounded-audit > ../score
measure bounded-status >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["bounded-target"].body as $t |
    $ix["bounded-gap"].body as $g |
    $ix["bounded-arena"].body == ($ix["bounded-linux"].body | del(.next) + {
        candidates:$t.candidates,complete:$t.complete,fresh_complete:$t.fresh_complete,
        mathlib:$g.mathlib,cpu_ns:$ix["bounded-rates"].body.cpu_ns,
        positions:{instructions:$t.instructions.position,wall_ns:$t.wall_ns.position,peak_bytes:$t.peak_bytes.position},
        wall_peer:$g.order[1],peer_same_run:$g.same_run,need_ns:$g.must_save_ns,
        next:["bounded-target","bounded-gap","bounded-peers-1"]})' ../index >/dev/null
measure bounded-linux bounded-target bounded-rates bounded-gap >> ../score
measure bounded-arena >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["bounded-speed"].body as $s |
    $ix["bounded-arena"].body as $linux |
    $ix["bounded-trim"].body as $cuts |
    $ix["bounded-since"].body as $since |
    $since.versions[0]==$ix["bounded-public"].body.ours.version and
    $since.versions[1]==$linux.versions[1] and $since.runs[1]==$linux.runs[1] and
    $since.matched==$linux.matched and $since.identical==$linux.correct[1] and
    $since.wall_ns.after==$linux.wall_ns[1] and $since.instructions.after==$linux.instructions[1] and
    $since.peak_bytes[1]==$linux.peak_bytes[1] and ($since.mathlib|not) and
    $ix["bounded-delta"].body == {
       versions:$linux.versions,order:$s.order,scope:$linux.scope,published_rank:$linux.published_rank,
       runs:$linux.runs,correct:$linux.correct,matched:$linux.matched,unit:"ns",wall:$linux.wall_ns,cpu:$linux.cpu_ns,
       instructions:$linux.instructions,peak_bytes:$linux.peak_bytes,position:$linux.positions,
       mac_wall:$s.mac.ns,mac_mathlib:$s.mathlib.ns,wtn_kernel_roots:$s.wtn.ns,vs_lean:$s.wtn.vs_lean,
       min_omissions_wall:{linux:$cuts.linux.wall_ns.min_omissions,mac:$cuts.mac.wall_ns.min_omissions},
       eligible:$linux.complete,fresh:$linux.fresh_complete,pr_mathlib:false,
       since_695:($since|{rev:.versions[0],run:.runs[0],wall_ns:.wall_ns.before,instructions:.instructions.before,
           peak_bytes:.peak_bytes[0],wall_wins:.wall_ns.wins}),
       next:["bounded-arena","bounded-speed","bounded-trim","bounded-since"]}' ../index >/dev/null
measure bounded-arena bounded-speed bounded-trim bounded-since >> ../score
measure bounded-delta >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["bounded-scatter-wtn"].body as $k |
    $ix["bounded-scatter-lib"].body as $l |
    $ix["bounded-slots"].body as $f |
    $ix["bounded-scatter"].body == {
       order:$k.order,official:$k.official,submitted:$k.submitted,both_modules_faster:$k.both_modules_faster,
       fixed_repeats:$f.fixed.repeats,wtn:($k.wtn|{ns,lean_ns,decls,roots,wins,pairs,met}),
       mathlib:($l.mathlib|{n,ns,instructions,rss}),
       next:["bounded-scatter-wtn","bounded-scatter-lib","bounded-slots","bounded-stacks"]}' ../index >/dev/null
measure bounded-scatter-wtn bounded-scatter-lib bounded-slots >> ../score
measure bounded-scatter >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["bounded-span-wtn"].body as $k |
    $ix["bounded-span-lib"].body as $l |
    $ix["bounded-feed"].body as $t |
    $ix["bounded-span-proof"].body as $p |
    $ix["bounded-span"].body == {
       order:$k.order,official:$k.official,submitted:$k.submitted,change:$k.change,
       wtn:($k.wtn|{ns,lean_ns,decls,roots,wins,pairs,met}),
       mathlib:($l.mathlib|{ns,n,instructions,rss}),
       index:($t.fifo|{block,expressions,bytes}),wtn_4k_sum:$t.wtn_sums[0].bytes,witnesses:$p.proof.rejected,
       next:["bounded-span-wtn","bounded-span-lib","bounded-feed","bounded-span-proof"]}' ../index >/dev/null
measure bounded-span-wtn bounded-span-lib bounded-feed bounded-span-proof >> ../score
measure bounded-span >> ../score
jq -e 'INDEX(.id) as $ix |
    $ix["bounded-horner-wtn"].body as $k |
    $ix["bounded-horner-lib"].body as $l |
    $ix["bounded-probes"].body as $t |
    $ix["bounded-polynomial"].body as $p |
    $ix["bounded-horner"].body == {
       order:$k.order,official:$k.official,submitted:$k.submitted,change:$k.change,
       wtn:($k.wtn|{ns,lean_ns,decls,roots,wins,pairs,met}),
       mathlib:($l.mathlib|{ns,n,instructions,rss,wall_wins}),
       probes:($t.trace|{small,extra,reverse_mismatch}),witnesses:$p.proof.rejected,
       next:["bounded-horner-wtn","bounded-horner-lib","bounded-probes","bounded-polynomial"]}' ../index >/dev/null
measure bounded-horner-wtn bounded-horner-lib bounded-probes bounded-polynomial >> ../score
measure bounded-horner >> ../score
jq -sce --slurpfile pages ../index '
    def saves($n): .[0].calls==$n and .[1].calls==1 and .[1].mcp_bytes<.[0].mcp_bytes and .[1].cli_bytes<.[0].cli_bytes;
    if (.[0:2]|saves(3)) and (.[2:4]|saves(4)) and (.[4:6]|saves(4)) and (.[6:8]|saves(3)) and (.[8:10]|saves(4)) and (.[10:12]|saves(4))
    then {unit:"UTF-8",includes_handshake:false,cli:"stdout with LF",mcp:"request and reply with LF",
        nodes:($pages[0]|length),before:.[0],after:.[1],arena:{before:.[2],after:.[3]},delta:{before:.[4],after:.[5]},
        scatter:{before:.[6],after:.[7]},span:{before:.[8],after:.[9]},horner:{before:.[10],after:.[11]}}
    else error("wire") end' ../score
