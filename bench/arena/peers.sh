#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
root=$PWD
out=.build/arena-peers
mkdir -p "$out"
stage=$(mktemp -d .build/peers.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
while read -r name repo rev blood; do
    case "$name:$repo" in
        leaner:https://github.com/CarterT27/leaner-public|blean:https://github.com/querygraph/blean) ;;
        *) exit 2 ;;
    esac
    dir="$stage/$name"
    git init -q "$dir"
    git -C "$dir" fetch -q --depth=1 "$repo.git" "$rev"
    git -C "$dir" checkout -q --detach "$rev"
    test "$(git -C "$dir" rev-parse HEAD)" = "$rev"
    case "$name" in
        leaner) test "$(sed -n 's/^BLOOD=//p' "$dir/arena-build.sh")" = "$blood" ;;
        blean)
            test "$(sed -n 's/^version=//p' "$dir/tools/bootstrap.sh")" = "$blood"
            grep -Fq "toolchain: \"$blood\"" "$dir/package.blood"
            sed -i '' '/toolchain:/d' "$dir/package.blood"
            ;;
    esac
    (cd "$dir" && "$root/.tools/blood/blood" build "$name.main" --release --opt 3 --lto full --offline -o "../$name-bin")
done <bench/arena/compilers.lock
for p in leaner blean; do
    mv "$stage/$p-bin" "$out/$p"
done
(cd "$out" && shasum -a 256 leaner blean) >"$stage/sha256"
mv "$stage/sha256" "$out/sha256"
