#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=relay
. bench/redex/pins.sh
old=$("$tool" pr-run "$first")
file=.build/round/pr-$old.json
raw=$out/results-$run.zip
tmp=$(mktemp -d "$out/job.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
verify() {
    printf '%s  %s\n' 3ad519bb10b22e8d2da34f4a989a26779a53045af7e488c41c1c08a84f63ad53 "$1" | shasum -a 256 -c -s
}
if [[ ${1:-} == --fetch && ! -f $raw ]]; then
    gh api repos/leanprover/lean-kernel-arena/actions/artifacts/18458247043/zip > "$tmp/run"
    verify "$tmp/run"
    mv "$tmp/run" "$raw"
fi
verify "$raw"
"$tool" pr-peers "$first" "$file" >/dev/null
unzip -p "$raw" '_results/blood-lean_*.json' | jq -sce --arg run "$run" --slurpfile old "$file" \
    --slurpfile base bench/route/linux.json -f bench/nested/job.jq > "$tmp/job"
cmp "$tmp/job" "$d/job.json"
cat "$tmp/job"
