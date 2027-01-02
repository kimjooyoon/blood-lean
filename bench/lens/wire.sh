#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
bin=${1:-.build/route/blood-lean}
mkdir -p .build/lens
tmp=$(mktemp -d .build/lens/wire.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
shasum -a 256 -c -s bench/lens/wtn.sha256
head -2 agent/messages.ndjson > "$tmp/init"
for module in Chain Budget; do
    file=.build/wtn/$module.ndjson
    names=()
    while read -r name; do names+=("$name"); done < <(jq -r --arg name "$module" '.trials[]|select(.module==$name)|.roots[]' bench/lens/timing.json)
    "$bin" replay "$file" "${names[@]}" > "$tmp/cli"
    "$bin" replay "$file" --scope "$module" | cmp - "$tmp/cli"
    for query in root roots module controls; do
        jq -c --arg query "$query" --arg module "$module" '
            def call($i): {jsonrpc:"2.0",id:$i,method:"tools/call",params:{name:"replay",arguments:.}};
            def names($n): [range($n)|"Missing.t"+tostring];
            .roots as $rs |
            if $query=="root" then $rs|to_entries[]|.key as $k|{root:.value}|call($k+1)
            elif $query=="roots" then {roots:$rs}|call(1)
            elif $query=="module" then {module:$module}|call(1)
            else
                [{roots:$rs|reverse},{roots:[$rs[0],"Missing.t"]},{module:"Missing"},
                 {roots:names(256)},{roots:names(257)},{roots:[]},{roots:[$rs[0],$rs[0]]},
                 {root:$rs[0],roots:$rs},{module:$module,root:$rs[0]},{module:$module,roots:$rs},
                 {module:""},{roots:[$rs[0],null]},{module:42},{roots:"x"},{root:null},{other:0},{}] |
                to_entries[]|.key as $k|.value|call($k+1)
            end' "$tmp/cli" > "$tmp/calls.$query"
        if [[ $query == controls ]]; then
            printf '%s\n' '{"jsonrpc":"2.0","id":18,"method":"tools/call","params":{"name":"replay","arguments":{"module":"Chain","module":"Budget"}}}' >> "$tmp/calls.$query"
        fi
        cat "$tmp/init" "$tmp/calls.$query" | "$bin" mcp "$file" > "$tmp/reply"
        tail -n +2 "$tmp/reply" > "$tmp/data.$query"
        jq -sce --slurpfile cli "$tmp/cli" --arg query "$query" --rawfile calls "$tmp/calls.$query" --rawfile data "$tmp/data.$query" '
            def payload: .result.content[0].text|fromjson;
            ($calls|split("\n")|length-1) as $n |
            if [.[].id]!=[range(1;$n+1)] or $cli[0].status!="verified" then error("frames")
            elif $query=="controls" then
                if $n!=18 or .[0].result.isError!=false or (.[0]|payload)!=($cli[0]|.roots|=reverse)
                    or any(.[1:4][];.result.isError!=true) or (.[1]|payload|.code)!="missing_theorem"
                    or (.[2]|payload|.code)!="scope_empty" or (.[3]|payload|.code)!="missing_theorem"
                    or any(.[4:][];.error.code!= -32602) then error("negative") else {controls:$n} end
            elif any(.[];.result.isError!=false) or
                (if $query=="root" then map(payload)!=[$cli[0] as $c|$c.roots[] as $r|$c|.roots=[$r]]
                 else $n!=1 or (.[0]|payload)!=$cli[0] end) then error("replay")
            else {calls:$n,request:($calls|utf8bytelength),reply:($data|utf8bytelength)} end' \
            "$tmp/data.$query" >> "$tmp/$module"
    done
    jq -sce --arg name "$module" '{name:$name,root:.[0],roots:.[1],module:.[2],controls:.[3].controls}' "$tmp/$module"
done | jq -sce '
    def total($k): map(.[$k])|{calls:map(.calls)|add,request:map(.request)|add,reply:map(.reply)|add};
    {scope:"startup_snapshot",metric:"utf8",handshake:false,discovery:false,identical_roots:true,
     root:total("root"),roots:total("roots"),module:total("module"),inputs:.}'
