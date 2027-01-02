#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
kit=$1
profdata=$2
out=.build/round
case "${3:-arena}" in arena|arena-695) ;; *) exit 2 ;; esac
mkdir -p "$out"
stage=$(mktemp -d "$out/train.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
mkdir "$stage/raw"
gold=$stage/Golden.ndjson
gzip -dc bench/round/Golden.ndjson.gz > "$gold"
hash=48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11
if command -v sha256sum >/dev/null; then
    printf '%s  %s\n' "$hash" "$gold" | sha256sum -c -
else
    printf '%s  %s\n' "$hash" "$gold" | shasum -a 256 -c -
fi
build() {
    "$kit" build blood_lean.arena.main --release --opt 3 --lto full --offline "$@"
}
build --pgo generate="$PWD/$stage/raw" -o "$stage/train"
if test "${4:-}" = burst; then
    (cd "$stage" && env -i LLVM_PROFILE_FILE=raw/kernel.profraw ./train --serial Golden.ndjson)
else
    LLVM_PROFILE_FILE="$PWD/$stage/raw/kernel.profraw" "$stage/train" "$gold"
fi
"$profdata" merge -o "$stage/kernel.profdata" "$stage/raw/kernel.profraw"
build --pgo use="$PWD/$stage/kernel.profdata" -o "$stage/kernel" >"$stage/log" 2>&1 || { cat "$stage/log" >&2; exit 1; }
cat "$stage/log" >&2
awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' "$stage/log"
"$stage/kernel" "$gold"
mv "$stage/kernel" "$out/${3:-arena}"
