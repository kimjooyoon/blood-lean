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
    if test -n "${ARENA_TARBALL:-}"; then
        cp "$ARENA_TARBALL" "$stage/archive"
    else
        curl -qfsSL --retry 2 --max-time 120 --max-filesize 16777216 "$base/lean-arena-tests.tar.gz" -o "$stage/archive"
    fi
    archive=$stage/archive
fi
mkdir "$stage/cases"
if valid "$archive"; then
    tar -xzf "$archive" -C "$stage/cases"
    if test "$archive" = "$stage/archive"; then mv "$archive" ".build/$round.tar.gz"; fi
elif test "$round" = 2027-01-01; then
    export LC_ALL=C
    names=$PWD/scripts/arena.list
    printf '%s  %s\n' ef9ab94fb8bae08fc25a60eb71d6d0f3bbee78a5770c43f724e66d412cc25c5b "$names" | shasum -a 256 -c -s
    tar -tvzf "$archive" -T "$names" >"$stage/entries"
    awk '$1 !~ /^-/ {exit 1} {size += $5; print $NF} END{if(NR != 493 || size != 86573331) exit 1}' "$stage/entries" >"$stage/files"
    sort "$stage/files" | cmp - "$names"
    tar -xzf "$archive" -C "$stage/cases" -T "$names"
    digest=e7b89083e6d15036ce0629f0af986de621da11ad4f968b5abef833c90f19f1a1
    (cd "$stage/cases" && xargs -n 500 shasum -a 256 <"$names") >"$stage/sums"
    printf '%s  %s\n' "$digest" "$stage/sums" | shasum -a 256 -c -s
else
    echo "Unexpected Arena archive for $round" >&2
    exit 1
fi
(cd "$stage/cases" && find good bad -name '*.ndjson' -type f | LC_ALL=C sort > list)
rm -rf ".build/arena-$round"
mv "$stage/cases" ".build/arena-$round"
printf '%s\n' "$digest" >".build/arena-$round/sha256"
