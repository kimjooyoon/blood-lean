#!/bin/sh
set -eu
set -o pipefail
cd "$(dirname "$0")/../.."
test "$#" = 4
key=$1
bytes=$2
digest=$3
workers=$4
case "$key" in
    mathlib|cslib|navier-stokes-euler) src=".build/arena-library/good/$key.ndjson.zst" ;;
    con-leche|cedar) src=".build/arena-library/good/$key.ndjson.gz" ;;
    init|std|perf/grind-ring-5|perf/unit-like-eta-fail) src=".build/arena-extended/good/$key.ndjson"
        if test -f "$src.gz"; then src="$src.gz"; fi ;;
    reachability) src=".build/arena-reach/good/$key.ndjson" ;;
    *) exit 2 ;;
esac
test -f "$src"
tmp=$(mktemp -d .build/flow/stream.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
mkfifo "$tmp/digest"
openssl dgst -sha256 -r < "$tmp/digest" > "$tmp/hash" &
reader=$!
unpack_export() {
    case "$src" in
        *.gz) gzip -dc "$src" ;;
        *.zst) zstd -qdc "$src" ;;
        *) cat "$src" ;;
    esac
}
status=0
unpack_export | tee "$tmp/digest" | /usr/bin/time -l .build/flow/arena --stream "$bytes" "$workers" > "$tmp/row" || status=$?
wait "$reader"
test "$status" = 0
test "$(awk '{print $1}' "$tmp/hash")" = "$digest"
cat "$tmp/row"
