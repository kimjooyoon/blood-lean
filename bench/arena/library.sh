#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
root=$PWD
fetch() (
    git init -q "$1"
    cd "$1"
    git remote add origin "$2"
    git fetch -q --depth 1 origin "$3" </dev/null
    git checkout -q --detach FETCH_HEAD
    test "$(git rev-parse HEAD)" = "$3"
)
verify() {
    printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -s || {
        printf '{"error":"input_hash","file":"%s"}\n' "${2##*/}" >&2
        exit 1
    }
}
release() {
    file=lean-$1-darwin_aarch64.tar.zst
    if test ! -x "$work/kit/bin/lean";then
        curl --retry 3 -fsSL --max-filesize "$2" "https://github.com/leanprover/lean4/releases/download/v$1/$file" -o "$work/kit.zst"
        verify "$3" "$work/kit.zst"
        mkdir -p "$work/kit"
        tar --strip-components 1 -xf "$work/kit.zst" -C "$work/kit" --exclude='*.ilean' --exclude='*/src'
        rm "$work/kit.zst"
    fi
    bin=$work/kit/bin
    export PATH="$bin:$PATH"
    unset LEAN_PATH LEAN_SYSROOT
    test "$("$bin/lean" --githash)" = "$4"
    "$bin/lean" --version >&2
}
emit_small() (
    name=$1
    mkdir -p "$work/source"
    if test "$name" = cedar;then
        release 4.36.0 637952376 49acada8749ad1343eff1224a3d2510ac61ed53363d37b5e738e8c587e7deabd 611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9
        fetch "$work/repo" https://github.com/cedar-policy/cedar-spec 326d93c24490c90607a3e257318e9c6a049c8116
        mv "$work/repo/cedar-lean" "$work/source/lean"
        cd "$work/source/lean"
        fetch .lake/packages/batteries https://github.com/leanprover-community/batteries b4b25a3886a16daacaf6615c2eea7170a6e8f458
        set -- Cedar
    else
        release 4.37.0 690178498 c2873ef9f2c3432ce57ae33a5a177cc5bb3a1e7d566c154ba3af5b85f0c68676 8ace68f13a4e75a6379035dc8cb6366221ca8c1d
        fetch "$work/source/lean" https://github.com/leanprover/con-leche 2605918cd2ebcb897eb357b29d3a3b7f8298a31e
        cd "$work/source/lean"
        set -- ConLeche.MainTheorem -- ConLeche.main_json_model ConLeche.main_no_False ConLeche.main_compare_json_model ConLeche.main_oleans ConLeche.main_compare_model ConLeche.main_modular ConLeche.main_modular_one
    fi
    export LEAN_NUM_THREADS=5
    "$bin/lake" build "$1" >&2
    LEAN_ABORT_ON_PANIC=1 "$bin/lake" env "$bin/leanexport" "$@" >"$out"
)
name=$1
case "$name" in cedar|con-leche) ;; *) exit 2 ;; esac
arena=af4cbec9706232708f9f113970d0c1cf4160cef3
expected=$(jq -er --arg rev "$arena" --arg n "$name" 'select(.revision==$rev)|.missing[]|select(.name==$n)|.sha256' bench/standings.json)
mkdir -p "$2/good" .build/arena-library/good
dest=$(cd "$2" && pwd)
out=$dest/good/$name.ndjson
cache=$root/.build/arena-library/good/$name.ndjson.gz
if test -f "$cache"; then
    gzip -dc "$cache" >"$out"
    verify "$expected" "$out"
else
    work=$(mktemp -d "$root/.build/lean-library.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    emit_small "$name"
    verify "$expected" "$out"
    gzip -1 -n -c "$out" >"$work/cache.gz"
    mv "$work/cache.gz" "$cache"
fi
printf 'good/%s.ndjson\n' "$name" >"$dest/list"
