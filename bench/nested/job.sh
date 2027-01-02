#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=nested
. bench/redex/pins.sh
old=$("$tool" pr-run "$first")
file=.build/round/pr-$old.json
raw=$out/results-$run.zip
tmp=$(mktemp -d "$out/job.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
verify() {
    printf '%s  %s\n' 24c660bb027c9da46f3ed032aafedddbc30082a5c842aa76856c5d4698cb357c "$1" | shasum -a 256 -c -s
}
if [[ ${1:-} == --fetch && ! -f $raw ]]; then
    gh api repos/leanprover/lean-kernel-arena/actions/artifacts/18451696630/zip > "$tmp/run"
    verify "$tmp/run"
    mv "$tmp/run" "$raw"
fi
verify "$raw"
"$tool" pr-peers "$first" "$file" >/dev/null
unzip -p "$raw" '_results/blood-lean_*.json' | jq -sce --arg run "$run" --slurpfile old "$file" \
    --slurpfile base bench/burst/linux.json -f "$d/job.jq" > "$tmp/job"
cmp "$tmp/job" "$d/job.json"
cat "$tmp/job"
