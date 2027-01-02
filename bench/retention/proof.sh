#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/retention
mkdir -p .build/retention
tmp=$(mktemp -d .build/retention/proof.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
cert() {
    cat "$src/Optimal.lean"
    jq -er -f "$src/certificate.jq" "$1"
}
cert "$src/trace.json" > "$tmp/Choice.lean"
lean -DwarningAsError=true "$tmp/Choice.lean"
jq '.allocation.penalties[1]+=1|.allocation.penalties[0]-=1' "$src/trace.json" > "$tmp/bad"
cert "$tmp/bad" > "$tmp/Test.lean"
if lean -DwarningAsError=true "$tmp/Test.lean" > "$tmp/err" 2>&1; then exit 1; fi
grep -q 'decide' "$tmp/err"
mv "$tmp/Choice.lean" .build/retention/Choice.lean
