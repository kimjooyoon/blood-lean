#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=fields
. bench/scratch/profile.sh
mkdir -p "$out"
tmp=$(mktemp -d "$out/reject.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
if [[ ${1:-} == build ]]; then
    kit=$PWD/.tools/blood/blood
    cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
    apply_kernel "$tmp"
    cp bench/relay/{weigh,weigh_main}.blood "$tmp/src/"
    cp bench/fields/reject.blood "$tmp/vendor/leaner/src/"
    (cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o bin >&2)
    mv "$tmp/bin" "$out/reject"
    exit
fi
for f in .build/arena-2027-01-01/bad/perf/*.ndjson; do
    name=${f##*/}
    key=perf/${name%.ndjson}
    sha=$(shasum -a 256 "$f"|cut -d' ' -f1)
    jq -e --arg key "$key" --arg sha "$sha" 'any(.cases[];.name==$key and .sha256==$sha and .expected==1)' bench/compose/ci.json >/dev/null
    "$out/reject" "$f" | jq -ce --arg key "$key" --arg sha "$sha" '
        if .verdict=="TypeMismatch" and .paths==.path_replays and .fired==.compared
        then {name:$key,sha256:$sha}+. else error("reject") end' >> "$tmp/rows"
done
jq -sce 'if length==8 and (map(.name)|unique|length)==8 and
        any(.[];.name=="perf/ite-taken-branch-bad" and .paths>50000 and .path_steps>=2*.paths)
    then {serial:true,official:false,rows:.,paths:map(.paths)|add,path_replays:map(.path_replays)|add}
    else error("coverage") end' "$tmp/rows"
