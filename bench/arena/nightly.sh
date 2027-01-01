#!/bin/sh
set -eu
set -o pipefail
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
root=$PWD
work=$(mktemp -d "$root/.build/lean-nightly.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cache=$root/.build/arena-439
mkdir -p "$cache"
ref=56a9f0ceb003b4113ddaa48287f3ca005f1da0c2
revision=c6685e8bb0e1c6d368d36708b14fcda440ec6b01
src=$root/bench/arena/Probe.lean
verify() { printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -s; }
stamp=$(shasum -a 256 "$src" | cut -d' ' -f1)
if ! test -s "$cache/Init.ndjson.zst" || ! test -s "$cache/Init.Prelude.ndjson.zst" ||
   ! test -s "$cache/Probe.ndjson.zst" || ! test -f "$cache/$stamp"; then
    bin=${LEAN_439_BIN:-}
    if test -z "$bin"; then
        test "$(df -k "$work" | awk 'END{print $4}')" -ge 3145728 || { echo '{"error":"insufficient_space"}' >&2; exit 1; }
        asset=lean-4.39.0-nightly-2026-12-20-darwin_aarch64.tar.zst
        curl -qfsSL --max-time 360 --retry 3 --max-filesize 709270507 \
            "https://github.com/leanprover/lean4-nightly/releases/download/nightly-2026-12-20/$asset" -o "$work/night.zst"
        verify ad21a8523f630a8f08ca3bb4f2f9def688a0da6b4a7c02dcb84c39ceb4d88f45 "$work/night.zst"
        tar --strip-components 1 -xf "$work/night.zst" -C "$work" --exclude='*.a' --exclude='*.ilean' --exclude='*/src' \
            '*/bin/lean' '*/bin/leanexport' '*/lib/lean/*.dylib' '*/lib/lean/Init*' '*/lib/*.dylib'
        rm "$work/night.zst"
        bin=$work/bin
    fi
    bin=$(cd "$bin" && pwd)
    (
        cd "$work"
        export PATH="$bin:$PATH" LEAN_PATH=$work LEAN_NUM_THREADS=2
        unset LEAN_SYSROOT
        test "$("$bin/lean" --githash)" = "$ref"
        cp "$src" Probe.lean
        "$bin/lean" -o Probe.olean Probe.lean >&2
        sed -e 's/let t : Prop := x/let t : Type := Prop/' -e '/^theorem intro/,$d' Probe.lean >Invalid.lean
        rc=0; "$bin/lean" Invalid.lean >report 2>&1 || rc=$?
        test "$rc" = 1 && grep -q 'type mismatch' report || exit 1
        "$bin/leanexport" Probe -- ArenaProbe.intro ArenaProbe.out ArenaProbe.castWrap >Probe.ndjson
        "$bin/leanexport" Init.Prelude >Init.Prelude.ndjson
        "$bin/leanexport" Init >Init.ndjson
        for n in Probe Init.Prelude Init; do zstd -q -T1 -3 -c "$n.ndjson" >"$n.ndjson.zst"; done
    )
else
    for n in Probe Init.Prelude Init; do zstd -qdc "$cache/$n.ndjson.zst" >"$work/$n.ndjson"; done
fi
for key in bad-prelude/forged-list-utf8encode-false bugs/let-slot-retry; do
    target=${key##*/}.ndjson
    if test -f "$cache/$target"; then
        cp "$cache/$target" "$work/$target"
    else
        curl -qfsSL --max-time 30 --max-filesize 131072 --retry 2 \
            "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$revision/tests/$key.ndjson" -o "$work/$target"
    fi
done
"$1" --nightly "$work" > "$work/audit"
if test -f "$work/Init.ndjson.zst"; then
    mv "$work"/*.zst "$cache/"
    touch "$cache/$stamp"
fi
mv "$work/forged-list-utf8encode-false.ndjson" "$work/let-slot-retry.ndjson" "$cache/"
cat "$work/audit"
