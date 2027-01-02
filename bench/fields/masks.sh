#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=fields
. bench/scratch/profile.sh
mkdir -p "$out"
tmp=$(mktemp -d "$out/masks.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
if [[ ${1:-} == build ]]; then
    kit=$PWD/.tools/blood/blood
    cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
    apply_kernel "$tmp"
    cp bench/relay/{weigh,weigh_main}.blood "$tmp/src/"
    cp bench/fields/masks.blood "$tmp/vendor/leaner/src/"
    (cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o bin >&2)
    mv "$tmp/bin" "$out/masks"
    exit
fi
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/golden"
gzip -dc bench/fields/FieldsTest.ndjson.gz > "$tmp/fields"
scan_mask() {
    printf '%s  %s\n' "$2" "$3" | shasum -a 256 -c -s
    "$out/masks" "$3" | jq -ce --arg name "$1" --arg sha "$2" '
        if .compact+.wide!=.expressions or .probes!=62*.compact or .closed>.compact then error("mask")
        else {name:$name,sha256:$sha}+. end' >> "$tmp/rows"
}
scan_mask Golden 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/golden"
scan_mask FieldsTest 291c5f089286ed56ebb1509b16472d18714717cb3b0db3e1264a7f84631b92e3 "$tmp/fields"
jq -r '.inputs[] | [.module,.sha256,(".build/wtn/"+.module+".ndjson")]|@tsv' bench/fields/weights.json > "$tmp/files"
jq -r '.rows[]|[.[0],.[1],(".build/arena-2027-01-01/good/perf/"+.[0]+".ndjson")]|@tsv' bench/fields/replay.json >> "$tmp/files"
jq -r '.rows[]|[.name,.sha256,(".build/arena-2027-01-01/bad/"+.name+".ndjson")]|@tsv' bench/fields/reject.json >> "$tmp/files"
while read -r name digest file; do scan_mask "$name" "$digest" "$file"; done < "$tmp/files"
jq -sce 'if length!=56 or (map(.name)|unique|length)!=56 then error("mask_scope") else
    {inputs:length,expressions:(map(.expressions)|add),compact:(map(.compact)|add),
     wide:(map(.wide)|add),probes:(map(.probes)|add),pages:(map(.pages)|max),rows:.} end' "$tmp/rows"
