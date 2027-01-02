#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
rev=e642869f50d8ff521cbc2be570c80afc3cdd6b32
out=.build/admission
mkdir -p "$out"
tmp=$(mktemp -d "$out/pr.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
repo=.
if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
    repo=$tmp/baseline
    git init -q "$repo"
    git -C "$repo" fetch -q --depth=1 https://github.com/kimjooyoon/blood-lean.git "$rev"
fi
git -C "$repo" archive "$rev" src scripts package.blood package.lock workspace.blood bench/round bench/scratch bench/packed bench/dispatch bench/stride bench/rows agent > "$tmp/base.tar"
tar -xf "$tmp/base.tar" -C "$tmp"
cp -R vendor "$tmp/"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && sh scripts/kernel.sh && sh bench/scratch/build.sh arena agent "$kit")
mv "$tmp/.build/agent/arena" "$out/arena-696"
