#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/frontier
tmp=$(mktemp -d "$out/cuts.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/input"
hash=48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11
printf '%s  %s\n' "$hash" "$tmp/input" | shasum -a 256 -c -s
for pass in 1 2 3; do "$out/audit" "$tmp/input" > "$tmp/$pass"; done
cmp "$tmp/1" "$tmp/2"
cmp "$tmp/1" "$tmp/3"
jq -ce --arg hash "$hash" '
    if .size!=2330 or .accepted!=45 or .rejected!=25 or .serial!=9 or .competing!=32 or
       .reused+.rechecked!=.accepted*.size or .reused!=4*(0+1+63+64+127+(.size/3|floor)+(.size/2|floor)+.size-2+.size-1)
    then error("coverage") else
        {fixture:$hash,workers:[1,2,4,8,16],repeats:3,synthetic:true,per_pass:.}
    end' "$tmp/1"
