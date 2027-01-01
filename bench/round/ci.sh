#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/round/ci.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
for run in 53131220544 53209666777; do
    gh run download "$run" --repo leanprover/lean-kernel-arena --name site-results --dir "$tmp/$run"
done
.build/round/compare ci "$tmp/53131220544/results.json" "$tmp/53209666777/results.json"
