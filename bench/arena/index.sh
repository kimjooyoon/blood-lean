#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
root=$PWD
stage=$(mktemp -d .build/arena-index.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
cp bench/arena/copy_audit.blood "$stage/src/"
(
    cd "$stage"
    compiler=$root/.tools/blood/blood
    src=vendor/leaner/src/parser.blood
    printf '%s  %s\n' afd3f7ddff6517511935a8c88fdcf75389bf5e0af3291a080be1a6599df018b6 "$src" | shasum -a 256 -c -s
    "$compiler" build blood_lean.copy_audit.main --release --opt 1 --offline -o reference
    patch -s -f -F0 -d vendor/leaner -p1 <"$root/bench/arena/index.patch"
    printf '%s  %s\n' 47031383df5b2a572891fcf7a6e2656644a212fcc69d79309c59734cf5075cdc "$src" | shasum -a 256 -c -s
    "$compiler" build blood_lean.arena.main --release --opt 3 --lto full --offline -o kernel
    "$compiler" build blood_lean.copy_audit.main --release --opt 1 --offline -o compact
    sed -E 's/^    \(\(\(n >> 2\).*/    (n \& 0).to_u32()/' "$src" >collision
    test "$(grep -Fxc '    (n & 0).to_u32()' collision)" = 1
    mv collision "$src"
    "$compiler" build blood_lean.copy_audit.main --release --opt 1 --offline -o collide
    shasum -a 256 kernel reference compact collide >sha256
) >&2
mkdir -p .build/arena-index
mv "$stage/kernel" "$stage/reference" "$stage/compact" "$stage/collide" "$stage/sha256" .build/arena-index/
