#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=apart
. bench/redex/pins.sh
old=$("$tool" pr-run "$first")
file=.build/round/pr-$old.json
raw=$out/results-$run.zip
tmp=$(mktemp -d "$out/job.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
verify() {
    printf '%s  %s\n' cf1882f8e6d9da700e66e622a1da349c7124e7acb4c63b2a09a826f4d8168536 "$1" | shasum -a 256 -c -s
}
if [[ ${1:-} == --fetch && ! -f $raw ]]; then
    gh api repos/leanprover/lean-kernel-arena/actions/artifacts/18453107536/zip > "$tmp/run"
    verify "$tmp/run"
    mv "$tmp/run" "$raw"
fi
verify "$raw"
"$tool" pr-peers "$first" "$file" >/dev/null
unzip -p "$raw" '_results/blood-lean_*.json' | jq -sce --arg run "$run" --slurpfile old "$file" \
    --slurpfile base bench/nested/linux.json -f bench/nested/job.jq > "$tmp/job"
cmp "$tmp/job" "$d/job.json"
cat "$tmp/job"
