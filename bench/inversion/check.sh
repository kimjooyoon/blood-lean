#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/inversion
tmp=$(mktemp -d "$out/masks.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/source" lean > "$tmp/InversionTest.lean"
"$out/source" roots > "$tmp/roots"
"$out/source" cases > "$tmp/pairs"
lean -R "$tmp" -DwarningAsError=true -o "$tmp/InversionTest.olean" "$tmp/InversionTest.lean"
LEAN_PATH="$PWD/$tmp" xargs .lake/build/bin/blood-lean-export InversionTest < "$tmp/roots" > "$tmp/packet"
"$out/masks" "$tmp/packet" > "$tmp/masks"
if "$out/masks" tests/fixtures/identity.ndjson > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
test ! -s "$tmp/out"
grep -qx MaskCoverage "$tmp/err"
bash bench/relay/mutations.sh .build/bounded "$tmp" full InversionTest 88 56 < "$tmp/pairs"
jq -sce --arg hash "$(shasum -a 256 "$tmp/packet" | cut -d' ' -f1)" --rawfile rows "$tmp/rows" --slurpfile masks "$tmp/masks" \
    -f bench/inversion/report.jq "$tmp/packet"
