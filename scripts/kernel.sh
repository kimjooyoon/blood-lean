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
fingerprint_leaner() (
    cd "$1"
    export LC_ALL=C
    shasum -a 256 LICENSE package.blood src/*.blood | shasum -a 256 | cut -d ' ' -f 1
)
upgrade=0
if test -d vendor/leaner; then
    current=$(fingerprint_leaner vendor/leaner)
    prior=2388728a99eacab29d36e1568d320601654112a27a470c18c2207a73a95bcc3b
    if test "$current" = "$prior" || test "$current" = "$(fingerprint_leaner "$stage/lib")" ||
        { test -f vendor/.leaner-sha && test "$current" = "$(cat vendor/.leaner-sha)"; }; then
        upgrade=1
    fi
fi
patch -s -f -F0 -d "$stage/lib" -p1 < scripts/arm64.patch
cp scripts/lanes.blood scripts/preludes.blood scripts/branches.blood scripts/depth.blood "$stage/lib/src/"
(
    cd "$stage/lib/src"
    sed -i '' 's/ needs { Pages }//g' byte_array.blood primitives.blood hc.blood branches.blood tc.blood recursor.blood inductive.blood preludes.blood
)
expected=786137f00fbb7db37767a35bce42f24547f57ca92e50f57b257faa59dfe6b775
if test "$(fingerprint_leaner "$stage/lib")" != "$expected"; then
    echo "leaner: patch fingerprint mismatch" >&2
    exit 1
fi
if test "$upgrade" = 1; then
    for name in check hc regions primitives lanes preludes branches depth byte_array tc recursor inductive; do cp "$stage/lib/src/$name.blood" vendor/leaner/src/; done
fi
if test -e vendor/leaner; then
    diff -r vendor/leaner "$stage/lib"
else
    mv "$stage/lib" vendor/leaner
fi
fingerprint_leaner vendor/leaner > "$stage/sha"
mv "$stage/sha" vendor/.leaner-sha
