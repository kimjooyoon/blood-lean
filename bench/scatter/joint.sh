#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/scatter
tmp=$(mktemp -d .build/scatter/joint.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
join_runs() {
    jq -sce -f "$p/joint.jq" bench/frontier/timing.json "$1" "$p"/{kernel,repeat,total}.json
}
join_runs "$p/pilot.json" > "$tmp/report"
for change in '.[0].binaries[1]=.[0].binaries[0]' '.[1].visits[0].ns[0]=0' \
    '.[1].visits[4].workers=16' '.[1].visits[34].roots+=1' '.[0].visits[0].tool=3' \
    '.[0].visits[0].export_sha256="bad"' '.[1]=.[0]' \
    'map(.binaries[0]=("a"*64))' 'map(.binaries[2]=("b"*64))' 'map(.binaries[3]=("c"*64))'; do
    jq -c "$change" "$p/pilot.json" > "$tmp/invalid"
    if join_runs "$tmp/invalid" > "$tmp/output" 2> "$tmp/error"; then exit 1; fi
    test ! -s "$tmp/output"
    grep -q joint_inputs "$tmp/error"
done
cat "$tmp/report"
