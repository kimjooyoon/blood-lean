#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=route
. bench/redex/pins.sh
old=$("$tool" pr-run "$first")
file=.build/round/pr-$old.json
raw=$out/results-$run.zip
tmp=$(mktemp -d "$out/job.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
verify() {
    printf '%s  %s\n' e5f412ef4c7e23b289224d5c2235f63894b950c27963605e9a92e086af1e317e "$1" | shasum -a 256 -c -s
}
if [[ ${1:-} == --fetch && ! -f $raw ]]; then
    gh api repos/leanprover/lean-kernel-arena/actions/artifacts/18454845631/zip > "$tmp/run"
    verify "$tmp/run"
    mv "$tmp/run" "$raw"
fi
verify "$raw"
"$tool" pr-peers "$first" "$file" >/dev/null
unzip -p "$raw" '_results/blood-lean_*.json' | jq -sce --arg run "$run" --slurpfile old "$file" \
    --slurpfile base bench/apart/linux.json -f bench/nested/job.jq > "$tmp/job"
cmp "$tmp/job" "$d/job.json"
cat "$tmp/job"
