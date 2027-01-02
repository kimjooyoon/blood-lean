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
    fields) tag=fields; query=fields-speed ;;
    compose) tag=compose; query=compose-speed ;;
    trail) tag=trail; query=trail-speed ;;
    witness) tag=witness; query=witness-speed ;;
    pivot) tag=pivot; query=pivot-speed ;;
    relay) tag=relay; query=relay-speed ;;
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
    : > ../score
    if [[ $tag == route || $tag == relay || $tag == pivot || $tag == witness || $tag == trail || $tag == compose || $tag == fields ]]; then
        sample() {
            jq -sc --args 'INDEX(.params.arguments.node) as $ix |
                $ARGS.positional|to_entries[]|$ix[.value]+{id:(.key+1)}' "$@" < ../calls > ../batch
            cat ../hello ../batch | "$bin" mcp | tail -n +2 > ../result
            jq -sce --rawfile input ../batch --rawfile output ../result --slurpfile pages ../index --rawfile raw ../cli '
                ($input|split("\n")[:-1]|map(fromjson)) as $requests |
                ($requests|map(.params.arguments.node)) as $ks |
                ($pages[0]|map(.id)) as $ids |
                if map(.id)!=[range(1;($ks|length)+1)] or any(.[];.result.isError!=false) or
                   map(.result.content[0].text|fromjson)!=[$ks[]|. as $k|$pages[0][$ids|index($k)].body]
                then error("batch") else
                {queries:$ks,calls:length,cli_bytes:([$ks[]|. as $k|($raw|split("\n"))[$ids|index($k)]|utf8bytelength+1]|add),
                 mcp_request_bytes:($input|utf8bytelength),mcp_reply_bytes:($output|utf8bytelength)} end' ../result >> ../score
        }
        if [[ $tag == relay || $tag == pivot || $tag == witness || $tag == trail || $tag == compose || $tag == fields ]]; then
            sample "$tag-perf" "$tag-wtn" "$tag-mathlib"
            sample "$tag-speed"
            if [[ $tag == fields ]]; then
                sample fields-perf fields-verdict fields-wtn fields-mathlib fields-audit fields-reject
                sample fields-result
                sample fields-score fields-omit fields-gap fields-wtn fields-groups fields-range
                sample fields-arena
                jq -e 'INDEX(.id) as $p | $p["fields-arena"].body as $r |
                  $r.pr==($p["fields-score"].body|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}) and
                  $p["fields-groups"].body as $parts |
                  $r.wall==($p["fields-omit"].body.wall_ns|{wins,positive_without_one,
                    min_without_one_x:(.lower.x*10000|round/10000),
                    accept_x:($parts.accept.wall_ns|.[0]/.[1]*10000|round/10000),
                    reject_x:($parts.reject.wall_ns|.[0]/.[1]*10000|round/10000)}) and
                  $r.peer==($p["fields-gap"].body|{name:.order[1],same_run,need_ns:.must_save_ns,min_cases:.min_cases_to_beat_at_peer_time}) and
                  $r.wtn_local==($p["fields-wtn"].body|{decls,roots,vs_lean:[$p["fields-range"].body.samples[][4]],met})' ../index >/dev/null
                jq -e 'INDEX(.id) as $p | $p["fields-speed"].body as $s | $p["fields-verdict"].body as $v |
                  $p["fields-audit"].body as $a | $p["fields-reject"].body as $b |
                  $s == {official:false,order:["compose","fields"],mac:$s.mac,wtn:$s.wtn,mathlib:$s.mathlib} and
                  ([$s.mac,$s.wtn,$s.mathlib]|map({official:false,order:$s.order}+.)) ==
                  [$p["fields-perf"].body,$p["fields-wtn"].body,$p["fields-mathlib"].body] and
                  $p["fields-result"].body == {official:false,order:$s.order,mac:($s.mac|{n,x}),
                    accept_x:$v.accept.x,reject_x:$v.reject.x,wtn:($s.wtn|{decls,roots,vs_lean,vs_parent:.x,met,pairs,wins}),
                    mathlib:($s.mathlib|{x,rss}),paths:[$a.paths,$a.path_replays],bad:[$b.paths,$b.path_replays]}' ../index >/dev/null
            elif [[ $tag == witness ]]; then
                sample witness-score witness-omit witness-wtn witness-audit
                sample witness-result
                jq -e 'INDEX(.id) as $p | $p["witness-result"].body as $r |
                  $p["witness-score"].body as $pr |
                  $r.pr==($pr|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}) and
                  $r.wall==($p["witness-omit"].body.wall_ns|{wins,positive_without_one}) and
                  $r.wtn_local==($p["witness-wtn"].body|{decls,roots,vs_lean,vs_parent:.x,met}) and
                  $r.audit_local==($p["witness-audit"].body|{reused,exact})' ../index >/dev/null
                jq -e 'INDEX(.id) as $p | $p["witness-speed"].body as $s |
                  $s == {official:false,order:["pivot","witness"],mac:$s.mac,wtn:$s.wtn,mathlib:$s.mathlib} and
                  ([$s.mac,$s.wtn,$s.mathlib]|map({official:false,order:$s.order}+.)) ==
                  [$p["witness-perf"].body,$p["witness-wtn"].body,$p["witness-mathlib"].body]' ../index >/dev/null
            elif [[ $tag == trail ]]; then
                sample trail-perf trail-without trail-wtn trail-gain trail-audit
                sample trail-local
                sample trail-score trail-omit trail-wtn trail-audit
                sample trail-result
                jq -e 'INDEX(.id) as $p | $p["trail-result"].body as $r |
                  $r.pr==($p["trail-score"].body|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}) and
                  $r.wall==($p["trail-omit"].body.wall_ns|{wins,positive_without_one,min_x:(.lower.x*10000|round/10000)}) and
                  $r.wtn_local==($p["trail-wtn"].body|{decls,roots,vs_lean,vs_parent:.x,met}) and
                  $r.audit_local==($p["trail-audit"].body|{segments,skipped_steps,replayed_steps})' ../index >/dev/null
                jq -e 'INDEX(.id) as $p | $p["trail-local"].body as $r |
                  $p["trail-without"].body as $w | $p["trail-audit"].body as $a |
                  $r.mac==($p["trail-perf"].body|{n,x}) and $r.without_x==$w.remaining.x and
                  $r.removed==$w.removed.id and $r.mathlib_x==$p["trail-gain"].body.mathlib[1] and
                  $r.wtn==($p["trail-wtn"].body|{vs_lean,vs_parent:.x,met}) and
                  $r.segments==$a.segments and $r.steps==[$a.skipped_steps,$a.replayed_steps]' ../index >/dev/null
                jq -e 'INDEX(.id) as $p | $p["trail-speed"].body as $s |
                  $s == {official:false,order:["witness","trail"],mac:$s.mac,wtn:$s.wtn,mathlib:$s.mathlib} and
                  ([$s.mac,$s.wtn,$s.mathlib]|map({official:false,order:$s.order}+.)) ==
                  [$p["trail-perf"].body,$p["trail-wtn"].body,$p["trail-mathlib"].body]' ../index >/dev/null
            elif [[ $tag == compose ]]; then
                sample compose-perf compose-without compose-wtn compose-gain compose-audit compose-replay
                sample compose-local
                sample compose-score compose-omit compose-wtn compose-audit compose-pairs
                sample compose-result
                jq -e 'INDEX(.id) as $p | $p["compose-result"].body as $r |
                  $r.pr==($p["compose-score"].body|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}) and
                  $r.wall==($p["compose-omit"].body.wall_ns|{wins,positive_without_one,min_x:(.lower.x*10000|round/10000)}) and
                  $r.wtn_local==($p["compose-wtn"].body|{decls,roots,vs_lean,vs_parent:.x,met,pairs,wins,median_x:($p["compose-pairs"].body.all.ratio_ppm[1]/1000000)}) and
                  $r.audit_local==($p["compose-audit"].body|{composed,restored})' ../index >/dev/null
                jq -e 'INDEX(.id) as $p | $p["compose-speed"].body as $s |
                  $p["compose-local"].body as $r | $p["compose-without"].body as $w |
                  $p["compose-audit"].body as $a | $p["compose-replay"].body as $t |
                  $s == {official:false,order:["trail","compose"],mac:$s.mac,wtn:$s.wtn,mathlib:$s.mathlib} and
                  ([$s.mac,$s.wtn,$s.mathlib]|map({official:false,order:$s.order}+.)) ==
                  [$p["compose-perf"].body,$p["compose-wtn"].body,$p["compose-mathlib"].body] and
                  $r == {official:false,order:$s.order,mac:($s.mac|{n,x}),removed:$w.removed.id,
                  without_x:$w.remaining.x,wtn:($s.wtn|{vs_lean,vs_parent:.x,met}),mathlib_x:$p["compose-gain"].body.mathlib[1],
                  composed:[$a.composed,$a.restored],replay:[$t.n,$t.totals[1],$t.totals[2]]}' ../index >/dev/null
            elif [[ $tag == pivot ]]; then
                jq -e 'INDEX(.id) as $p | $p["pivot-speed"].body as $s |
                  $s == {official:false,order:["relay","pivot"],mac:$s.mac,wtn:$s.wtn,mathlib:$s.mathlib} and
                  ([$s.mac,$s.wtn,$s.mathlib]|map({official:false,order:$s.order}+.)) ==
                  [$p["pivot-perf"].body,$p["pivot-wtn"].body,$p["pivot-mathlib"].body]' ../index >/dev/null
            fi
        else
            sample route-linux route-target route-history
            sample route-score
        fi
    fi
    rc=0
    "$bin" graph "$tag-none" > ../failure || rc=$?
    test "$rc" = 2
)
jq -sce --arg tag "$tag" --arg query "$query" --slurpfile pages "$tmp/index" --slurpfile unknown "$tmp/failure" --slurpfile cli "$tmp/cli" \
    --slurpfile score "$tmp/score" --rawfile calls "$tmp/calls" --rawfile reply "$tmp/reply" --rawfile stdout "$tmp/cli" '
    def size: utf8bytelength+1;
    ($pages[0]|map(.body)) as $data | ($pages[0]|map(.id)) as $keys |
    ($keys|index($query)) as $i |
    def sum3($raw;$first): ($raw|split("\n")|.[$first:$first+3]|map(size)|add);
    (if $tag=="route" or $tag=="relay" or $tag=="pivot" or $tag=="fields" or $tag=="witness" or $tag=="trail" or $tag=="compose" then
        {score:{before:$score[0],after:$score[1],metric:"utf8",first_id:1,includes_handshake:false}}
     elif $tag=="burst" then {separate:{calls:3,cli_bytes:sum3($stdout;1),
        mcp_request_bytes:sum3($calls;1),mcp_reply_bytes:sum3($reply;2)}}
     elif ($tag=="nested" or $tag=="apart") then
        ($keys|index($tag+"-linux")) as $n |
        {arena:{query:$keys[$n],cli_bytes:($stdout|split("\n")|.[$n]|size),
           mcp_request_bytes:($calls|split("\n")|.[$n]|size),mcp_reply_bytes:($reply|split("\n")|.[$n+1]|size)}}
     else {} end) as $group |
    ((if $tag=="fields" or $tag=="witness" or $tag=="trail" or $tag=="compose" then
        if ($score|length)!=(if $tag=="trail" or $tag=="compose" or $tag=="fields" then 6 else 4 end) or $score[2].calls!=(if $tag=="compose" or $tag=="fields" then 6 elif $tag=="trail" then 5 else 4 end) or $score[3].calls!=1 or
           ($score[3]|.mcp_request_bytes+.mcp_reply_bytes)>=($score[2]|.mcp_request_bytes+.mcp_reply_bytes)
        then error("result_cost") else
           {result:{before:$score[2],after:$score[3],metric:"utf8",first_id:1,includes_handshake:false}}
        end
     else {} end) + (if $tag=="trail" or $tag=="compose" or $tag=="fields" then
        if $score[4].calls!=(if $tag=="fields" then 6 elif $tag=="compose" then 5 else 4 end) or $score[5].calls!=1 or
           ($score[5]|.mcp_request_bytes+.mcp_reply_bytes)>=($score[4]|.mcp_request_bytes+.mcp_reply_bytes)
        then error("pr_result_cost") else
           {pr_result:{before:$score[4],after:$score[5],metric:"utf8",first_id:1,includes_handshake:false}}
        end
     else {} end)) as $decision |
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
        mcp_reply_bytes:($reply|split("\n")|.[$i+1]|size),includes_handshake:false}+$group+$decision end' "$tmp/reply"
