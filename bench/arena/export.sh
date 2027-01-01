#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = 'Darwin arm64'
root=$PWD
out=$root/.build/arena-extended
mkdir -p .build
test ! -e "$out" || { echo "$out already exists" >&2; exit 2; }
work=$(mktemp -d "$root/.build/lean-export.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
verify() {
    printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -s
}
bin=${LEAN_ARENA_BIN:-}
if test -z "$bin"; then
    name=lean-4.38.0-rc1-darwin_aarch64.tar.zst
    curl -fsSL --retry 3 --max-filesize 712685066 \
        "https://github.com/leanprover/lean4/releases/download/v4.38.0-rc1/$name" -o "$work/kit.zst"
    verify f16296629bec3c2e4d782f3b095fef57724ec5e4d8d78baef1bea84831b7cd15 "$work/kit.zst"
    mkdir "$work/kit"
    tar --strip-components 1 -xf "$work/kit.zst" -C "$work/kit" \
        --exclude='*.a' --exclude='*.ilean' --exclude='*/src' --exclude='*/include'
    rm "$work/kit.zst"
    bin=$work/kit/bin
fi
bin=$(cd "$bin" && pwd)
"$bin/lean" --version | grep -Fq '4b0b4e960f459d46bcc702df65fcda065cba602f'
export PATH="$bin:$PATH"
unset LEAN_PATH LEAN_SRC_PATH LEAN_SYSROOT
rev=af4cbec9706232708f9f113970d0c1cf4160cef3
test "$(jq -r .revision bench/standings.json)" = "$rev"
mkdir -p "$work/data/good/perf"
emit() (
    key=$1; source=$2; sha=$3; shift 3
    file=$work/data/good/$key.ndjson
    expected=$(jq -er --arg k "$key" '.missing[]|select(.name==$k)|.sha256' "$root/bench/standings.json")
    mkdir "$work/${key##*/}"
    cd "$work/${key##*/}"
    curl -fsSL --retry 3 --max-filesize 65536 \
        "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$rev/tests/$source.lean" -o Test.lean
    verify "$sha" Test.lean
    printf 'name = "test"\n\n[[lean_lib]]\nname = "Test"\n' > lakefile.toml
    "$bin/lake" build Test >&2
    LEAN_ABORT_ON_PANIC=1 "$bin/lake" env "$bin/leanexport" Test "$@" > "$file"
    verify "$expected" "$file"
    gzip -1 -n "$file"
    printf 'good/%s.ndjson\n' "$key" >>"$work/data/list"
)
emit init init_module 89512109e4dcd6d67cf85d24d91591ba2f07bbea42cea6886322f25e54ce71e7
emit std std_module 482ee84b04266c15df76bcbae1d3f8da72fc68a636835341110758e114461aaa
emit perf/grind-ring-5 perf/grind-ring-5 2c63043ff996314f5190f5c7fbbe5a25296f01f9afeb6713bd285201d36e2592 -- thm String.ofList Char.ofNat
emit perf/unit-like-eta-fail perf/unit-like-eta-fail 75a7ec31e8d5de4545d3e658ebd8cc36a1cfdbf1e1e734bd3e3a1e7c2b47027b -- unit_like_eta_fail
mv "$work/data" "$out"
cat "$out/list"
