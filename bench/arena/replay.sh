#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
root=$PWD
stage=$(mktemp -d .build/arena-replay.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
head=8d0b497a98d91b40ba71fb0e98c228df25f7feee
curl -qfsSL --retry 3 --max-time 25 --max-filesize 65536 \
    "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$head/checkers/blood-lean.yaml" -o "$stage/entry.yaml"
printf '%s  %s\n' 4fffdc0dddbdcabb66a0f33081f451429d362db44b57e42c4f3099354292e706 "$stage/entry.yaml" | shasum -a 256 -c -s
rev=$(sed -n 's/^rev: //p' "$stage/entry.yaml")
base=.
if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
    base=$stage/history
    git init -q "$base"
    git -C "$base" fetch -q --depth 1 https://github.com/kimjooyoon/blood-lean.git "$rev"
    test "$(git -C "$base" rev-parse FETCH_HEAD)" = "$rev"
fi
mkdir -p "$stage/pr/.tools"
git -C "$base" archive "$rev" src scripts bench/arena/build.sh Makefile package.blood package.lock workspace.blood >"$stage/source.tar"
tar -xf "$stage/source.tar" -C "$stage/pr"
ln -s "$root/.tools/blood" "$stage/pr/.tools/blood"
(cd "$stage/pr" && sh bench/arena/build.sh) >&2
"$1" --replay "$stage" "$2" "$head"
