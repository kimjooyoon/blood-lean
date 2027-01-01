#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
round=$1
base=https://arena.lean-lang.org/round/$round
case "$round" in
    2026-09) digest=98a69742b538296c5f413d0527dfeef8c4d1815fe64b12c8623cd33de63bee0d ;;
    2026-12) digest=9eed60df0425cd93b7b672c507441d21734119e40ea448f524046a93ad7354d2 ;;
    2027-01-01) digest=9efd956f9d60b2024b772ecdc7090a2d851f5cdd3ac54b2c7579594c2b324cbd; base=https://arena.lean-lang.org ;;
    *) exit 2 ;;
esac
mkdir -p .build
stage=$(mktemp -d .build/arena-XXXXXXXX)
trap 'rm -r "$stage"' EXIT
archive=".build/$round.tar.gz"
valid() {
    test -f "$1" && test "$(shasum -a 256 "$1" | cut -d ' ' -f 1)" = "$digest"
}
if ! valid "$archive"; then
    curl -fsSL --retry 2 --max-filesize 16777216 "$base/lean-arena-tests.tar.gz" -o "$stage/archive"
    valid "$stage/archive" || { echo "Unexpected Arena archive for $round" >&2; exit 1; }
    mv "$stage/archive" "$archive"
fi
mkdir "$stage/cases"
tar -xzf "$archive" -C "$stage/cases"
(cd "$stage/cases" && find good bad -name '*.ndjson' -type f | LC_ALL=C sort > list)
rm -rf ".build/arena-$round"
mv "$stage/cases" ".build/arena-$round"
printf '%s\n' "$digest" >".build/arena-$round/sha256"
