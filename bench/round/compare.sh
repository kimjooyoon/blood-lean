#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
rev=7dcca38378cc3c7acce8625c9ece306f94be1681
root=$PWD
stage=$(mktemp -d .build/round/trials.XXXXXXXX)
trap 'rm -r "$stage"' EXIT
mkdir -p "$stage/old/.tools"
repo=.
if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
    repo=$stage/base
    git init -q "$repo"
    git -C "$repo" fetch -q --depth 1 https://github.com/kimjooyoon/blood-lean.git "$rev"
    test "$(git -C "$repo" rev-parse FETCH_HEAD)" = "$rev"
fi
git -C "$repo" archive "$rev" src scripts bench/arena/build.sh Makefile package.blood package.lock workspace.blood > "$stage/source.tar"
tar -xf "$stage/source.tar" -C "$stage/old"
ln -s "$root/.tools/blood" "$stage/old/.tools/blood"
(cd "$stage/old" && sh bench/arena/build.sh) >&2
mv "$stage/old/.build/blood-lean-arena" .build/round/previous
for name in cslib navier-stokes-euler cedar con-leche; do
    file=$stage/input/good/$name.ndjson
    sh bench/arena/replay-input.sh "$name" "$stage/input" >&2
    .build/round/compare sample "$name" "$file" > "$stage/$name.json"
    unlink "$file"
done
jq -sc '.' "$stage/cslib.json" "$stage/navier-stokes-euler.json" "$stage/cedar.json" "$stage/con-leche.json" > "$stage/rows.json"
.build/round/compare table "$stage/rows.json" >&2
cat "$stage/rows.json"
