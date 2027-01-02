#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/horner
tmp=$(mktemp -d "$out/trace.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for bin in reference probe; do
    for dataset in Chain Budget; do
        "$out/$bin" ".build/wtn/$dataset.ndjson" > "$tmp/$bin-$dataset"
    done
done
"$out/collision" collision > "$tmp/forced"
jq -sce -f bench/horner/replay.jq "$tmp"/{reference-Chain,reference-Budget,probe-Chain,probe-Budget,forced} bench/frontier/timing.json
