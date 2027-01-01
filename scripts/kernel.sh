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
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum LICENSE package.blood src/*.blood | sha256sum | cut -d ' ' -f 1
    else
        shasum -a 256 LICENSE package.blood src/*.blood | shasum -a 256 | cut -d ' ' -f 1
    fi
)
upgrade=0
if test -d vendor/leaner; then
    current=$(fingerprint_leaner vendor/leaner)
    prior=9a29032d097c89425cda16576c9e7e85fc1e080cdb5967459f4a9d18ef004d3d
    if test "$current" = "$prior" || test "$current" = "$(fingerprint_leaner "$stage/lib")" ||
        { test -f vendor/.leaner-sha && test "$current" = "$(cat vendor/.leaner-sha)"; }; then
        upgrade=1
    fi
fi
patch -s -f -F0 -d "$stage/lib" -p1 < scripts/arm64.patch
cp scripts/lanes.blood scripts/joint.blood scripts/restore.blood scripts/preludes.blood scripts/branches.blood scripts/depth.blood scripts/retained.blood scripts/storage.blood "$stage/lib/src/"
(
    cd "$stage/lib/src"
    for f in byte_array.blood primitives.blood hc.blood branches.blood tc.blood recursor.blood inductive.blood preludes.blood; do
        sed 's/ needs { Pages }//g' "$f" > "$f.tmp"
        mv "$f.tmp" "$f"
    done
)
expected=f4d10f71f0441ca3192214f21002cb6e74f7e4881d03d43235094d815423e1e3
if test "$(fingerprint_leaner "$stage/lib")" != "$expected"; then
    echo "leaner: patch fingerprint mismatch" >&2
    exit 1
fi
if test "$upgrade" = 1; then
    for name in check parser hc expr big_nats regions primitives primitive_manifest lanes joint restore preludes branches depth byte_array tc recursor inductive retained storage; do cp "$stage/lib/src/$name.blood" vendor/leaner/src/; done
fi
if test -e vendor/leaner; then
    diff -r vendor/leaner "$stage/lib"
else
    mv "$stage/lib" vendor/leaner
fi
fingerprint_leaner vendor/leaner > "$stage/sha"
mv "$stage/sha" vendor/.leaner-sha
