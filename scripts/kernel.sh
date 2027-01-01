#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
rev=7b656ced26a41915cd0eadff3c23afc8c1c6c947
mkdir -p vendor
stage=$(mktemp -d vendor/.leaner.XXXXXXXX)
trap 'rm -r "$stage"' EXIT
git init -q "$stage/upstream"
git -C "$stage/upstream" fetch -q --depth 1 https://github.com/CarterT27/leaner-public.git "$rev"
git -C "$stage/upstream" checkout -q --detach "$rev"
test "$(git -C "$stage/upstream" rev-parse HEAD)" = "$rev"
mkdir -p "$stage/lib/src"
cp "$stage/upstream/LICENSE" "$stage/lib/"
for f in "$stage"/upstream/src/*.blood; do
    case "$f" in */main.blood|*/lean_cli.blood) continue ;; esac
    cp "$f" "$stage/lib/src/"
done
sed '/entry:/d' "$stage/upstream/package.blood" > "$stage/lib/package.blood"
pristine=0
if test -d vendor/leaner && diff -qr vendor/leaner "$stage/lib" >/dev/null; then
    pristine=1
fi
patch -s -f -F0 -d "$stage/lib" -p1 < scripts/arm64.patch
cp scripts/lanes.blood "$stage/lib/src/"
if test "$pristine" = 1; then
    for name in check hc regions lanes; do cp "$stage/lib/src/$name.blood" vendor/leaner/src/; done
elif test -e vendor/leaner; then
    diff -r vendor/leaner "$stage/lib"
else
    mv "$stage/lib" vendor/leaner
fi
