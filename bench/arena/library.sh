#!/bin/sh
set -eu
set -o pipefail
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
fetch_packages() (
    cd "$1"
    verify "$2" lake-manifest.json
    mkdir -p .lake/packages
    jq -r '.packages[]|[.name,.url,.rev]|@tsv' lake-manifest.json >"$work/deps"
    while read -r name url pin; do
        fetch ".lake/packages/$name" "$url" "$pin"
    done <"$work/deps"
)
unpack_math() (
    mkdir -p "$work/groups"
    find "$work/cache" -name '*.ltar' -type f | LC_ALL=C sort >"$work/archive-list"
    split -l 192 "$work/archive-list" "$work/groups/set-"
    for group in "$work"/groups/set-*; do
        test "$(df -k "$work" | awk 'END{print $4}')" -ge 1048576 || { echo "free space below 1 GiB" >&2;exit 1; }
        mkdir "$work/batch"
        (
            cd "$work/batch"
            "$bin/leantar" --jobs 4 -x - <"$group"
            bsdtar --format cpio -cf - .lake | ditto -x --hfsCompression - "$work/lib"
        )
        rm -r "$work/batch"
    done
)
shrink_kit() (
    cd "$work/kit/lib/lean"
    for m in Init Std Lean Lake; do
        test -d "$m"
        mkdir "$work/packing"
        bsdtar --format cpio -cf - "$m" | ditto -x --hfsCompression - "$work/packing"
        diff -rq "$m" "$work/packing/$m"
        rm -r "$m"
        mv "$work/packing/$m" "$m"
        rmdir "$work/packing"
    done
)
attach_cs() (
    fetch "$work/cslib" https://github.com/leanprover/cslib 8279282593a9c0903f6632ff173309b06808747f
    cd "$work/cslib"
    verify f27df2c0472357ebdf5f7a4f6a8bd2c6bc36bd4f1b22515d626a2214b099916c lake-manifest.json
    mkdir -p .lake/packages
    ln -s "$work/lib" .lake/packages/mathlib
    jq -r '.packages[]|[.name,.rev]|@tsv' lake-manifest.json >"$work/links"
    while read -r name rev; do
        if test "$name" != mathlib; then ln -s "$work/lib/.lake/packages/$name" ".lake/packages/$name"; fi
        test "$(git -C ".lake/packages/$name" rev-parse HEAD)" = "$rev"
    done <"$work/links"
)
build_writer() (
    mkdir -p "$work/writer"
    cd "$work/writer"
    for file in LeanExport/Basic.lean LeanExport.lean; do
        curl -fsSL --retry 3 --max-filesize 65536 \
            "https://raw.githubusercontent.com/leanprover/lean4/4b0b4e960f459d46bcc702df65fcda065cba602f/src/$file" -o "${file##*/}"
    done
    verify 3b2b1e6435a4a4c6000f4b43dbcb463a2674347130a412c9798a203cdbb865f1 Basic.lean
    verify ec95c53d108c5b014e7a53d6b88a4dbe41dc75c2e55102b2f8211268fcb94cf5 LeanExport.lean
    sed '/^public import Lean$/a\
public import LeanExport.Parse
' Basic.lean >Packed.lean
    printf '\n' >>Packed.lean
    sed -n '/^open Lean LeanExport/,$p' LeanExport.lean | sed 's/^def main/public def main/' >>Packed.lean
    patch -s -p1 <"$root/bench/arena/leanexport.patch"
    verify 5c7b48c1b5b6d462b7458579591a1eb5e127437322f3a4ecf1dc1665a24bd6ef Packed.lean
    "$bin/lean" -c Packed.c Packed.lean
    "$bin/leanc" -O3 Packed.c -lLeanExport -o "$bin/pkexport"
)
prepare_math() {
    release 4.38.0-rc1 712685066 f16296629bec3c2e4d782f3b095fef57724ec5e4d8d78baef1bea84831b7cd15 4b0b4e960f459d46bcc702df65fcda065cba602f
    fetch "$work/lib" https://github.com/leanprover-community/mathlib4 59eeb892afd065d2c2235b764388c2ea2f47e00b
    fetch_packages "$work/lib" d3835660c8c4fc3b03a7f788ed1814a0b702185e113c4177c7e0b96e0c9b2476
    export LEAN_NUM_THREADS=4 MATHLIB_NO_CACHE_ON_UPDATE=1 MATHLIB_CACHE_DIR="$work/cache"
    (
        cd "$work/lib"
        "$bin/lake" build cache >&2
        "$bin/lake" exe cache get- Mathlib >&2
        unpack_math
        test -f .lake/build/lib/lean/Mathlib.olean
        rm -r "$work/cache"
        shrink_kit
    )
}
emit_math() (
    writer=$bin/leanexport
    case "$1" in
        cslib)
            attach_cs
            cd "$work/cslib"
            export LEAN_NUM_THREADS=2
            "$bin/lake" build Cslib >&2
            set -- Cslib ;;
        mathlib)
            build_writer >&2
            writer=$bin/pkexport
            rows=118667316
            SLOT_BITS=8
            while test "$((1 << SLOT_BITS))" -lt "$((rows + rows / 8))"; do SLOT_BITS=$((SLOT_BITS + 1)); done
            test "$SLOT_BITS" -le 27
            export SLOT_BITS
            cd "$work/lib"
            set -- Mathlib ;;
        *) exit 2 ;;
    esac
    LEAN_ABORT_ON_PANIC=1 "$bin/lake" env "$writer" "$@"
)
arena=af4cbec9706232708f9f113970d0c1cf4160cef3
cache_dir=$root/.build/arena-library/good
mkdir -p "$cache_dir"
lookup() {
    jq -er --arg rev "$arena" --arg n "$1" 'select(.revision==$rev)|.missing[]|select(.name==$n)|[.sha256,.size]|@tsv' "$root/bench/standings.json"
}
large_inputs() (
    command -v zstd >/dev/null
    work=$(mktemp -d "$root/.build/lean-library.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    for suite in "$@"; do
        case "$suite" in cslib|mathlib) ;; *) exit 2 ;; esac
        cache=$cache_dir/$suite.ndjson.zst
        expected=$(lookup "$suite"|cut -f1)
        if ! test -f "$cache"; then
            if ! test -x "$work/kit/bin/lean"; then prepare_math; fi
            emit_math "$suite" | zstd -q -T1 -3 -c >"$work/$suite.zst"
            got=$(zstd -qdc "$work/$suite.zst" | shasum -a 256 | cut -d' ' -f1)
            test "$got" = "$expected" || { printf '{"error":"export_hash","name":"%s","sha256":"%s"}\n' "$suite" "$got" >&2; exit 1; }
            mv "$work/$suite.zst" "$cache"
        elif test "$prepare_only" = 1; then
            test "$(zstd -qdc "$cache" | shasum -a 256 | cut -d' ' -f1)" = "$expected" || { echo '{"error":"cached_hash"}' >&2;exit 1; }
        fi
    done
)
prepare_only=0
if test "$1" = --prepare; then
    prepare_only=1
    shift
    test "$#" -gt 0
    large_inputs "$@"
    exit 0
fi
name=$1
case "$name" in
    cedar|con-leche) ext=gz ;;
    mathlib|cslib) ext=zst; large_inputs "$name" ;;
    *) exit 2 ;;
esac
entry=$(lookup "$name")
expected=$(printf '%s\n' "$entry"|cut -f1)
bytes=$(printf '%s\n' "$entry"|cut -f2)
mkdir -p "$2/good"
dest=$(cd "$2" && pwd)
out=$dest/good/$name.ndjson
cache=$cache_dir/$name.ndjson.$ext
test "$(df -k "$dest" | awk 'END{print $4}')" -gt "$((bytes / 1024 + 1048576))" || { echo '{"error":"insufficient_space"}' >&2;exit 1; }
if test "$ext" = zst; then
    zstd -qdc "$cache" >"$out"
elif test -f "$cache"; then
    gzip -dc "$cache" >"$out"
else
    work=$(mktemp -d "$root/.build/lean-library.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    emit_small "$name"
fi
verify "$expected" "$out"
if test "$ext" = gz && ! test -f "$cache"; then
    gzip -1 -n -c "$out" >"$work/cache.gz"
    mv "$work/cache.gz" "$cache"
fi
printf 'good/%s.ndjson\n' "$name" >"$dest/list"
