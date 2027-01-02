#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-bounded}
case "$profile" in bounded|scatter|span|horner) ;; *) exit 2 ;; esac
out=.build/inversion
probe=$out
if [[ $profile != bounded ]]; then probe=.build/$profile; fi
tmp=$(mktemp -d "$out/masks.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/source" lean > "$tmp/InversionTest.lean"
"$out/source" roots > "$tmp/roots"
"$out/source" cases > "$tmp/pairs"
lean -R "$tmp" -DwarningAsError=true -o "$tmp/InversionTest.olean" "$tmp/InversionTest.lean"
LEAN_PATH="$PWD/$tmp" xargs .lake/build/bin/blood-lean-export InversionTest < "$tmp/roots" > "$tmp/packet"
"$probe/masks" "$tmp/packet" > "$tmp/masks"
if "$probe/masks" tests/fixtures/identity.ndjson > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
test ! -s "$tmp/out"
grep -qx MaskCoverage "$tmp/err"
bash bench/relay/mutations.sh ".build/$profile" "$tmp" full InversionTest 88 56 < "$tmp/pairs"
jq -sce --arg profile "$profile" --arg hash "$(shasum -a 256 "$tmp/packet" | cut -d' ' -f1)" --rawfile rows "$tmp/rows" --slurpfile masks "$tmp/masks" \
    -f bench/inversion/report.jq "$tmp/packet"
