#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/pipe/replay.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
bash bench/redex/pipe.sh pipe
sh bench/scratch/check.sh pipe > "$tmp/archive"
sh agent/test.sh pipe > "$tmp/agent"
bash bench/redex/stream.sh pipe > "$tmp/stream"
bash bench/pipe/prefilled.sh > "$tmp/pre"
jq -sce -f bench/pipe/result.jq "$tmp/archive" "$tmp/agent" "$tmp/stream" "$tmp/pre" \
    bench/fold/checks.json bench/fold/stream.json
