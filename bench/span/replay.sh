#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
dir=.build/span
tmp=$(mktemp -d "$dir/feed.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
run() {
    local label=$1 file=$2 size=$3 block=$4 engine=$5
    local ready="$file" producer=
    case "$file" in
        *.zst)
            ready="$tmp/feed"
            mkfifo "$ready"
            zstd -qdc "$file" > "$ready" &
            producer=$! ;;
        *.gz)
            ready="$tmp/feed"
            mkfifo "$ready"
            gzip -dc "$file" > "$ready" &
            producer=$! ;;
    esac
    "$dir/$engine" "$ready" "$size" "$block" > "$tmp/$engine"
    if [[ -n $producer ]]; then wait "$producer"; rm "$ready"; fi
}
pair() {
    local label=$1 file=$2 size=$3 block=$4
    run "$@" reference
    run "$@" compact
    jq -sce --arg m "$label" '
        . as [$a,$b] |
        def meta: del(.entries,.capacity,.steps);
        if length!=2 or ($a|meta)!=($b|meta) or $a.slot_bytes!=16 or $a.entries<$b.entries or $a.capacity<$b.capacity
        then error("representative_mismatch") else
        ($a|meta) + {module:$m,counts:map({entries,capacity,steps})} end' "$tmp"/{reference,compact}
}
case ${1:-quick} in
    quick)
        gzip -dc bench/round/Golden.ndjson.gz > "$tmp/golden"
        for m in Chain Budget Golden; do
            file=.build/wtn/$m.ndjson
            if [[ $m == Golden ]]; then file="$tmp/golden"; fi
            for block in 4096 1048576; do pair "$m" "$file" 0 "$block"; done
        done ;;
    extended)
        for m in init std; do
            file=".build/arena-extended/good/$m.ndjson.gz"
            pair "$m" "$file" 0 1048576
            pair "$m" "$file" 0 8192
        done
        file=.build/arena-library/good/mathlib.ndjson.zst
        test "$(shasum -a 256 "$file" | cut -d' ' -f1)" = "$(jq -r .archive bench/bounded/mathlib.json)"
        pair mathlib "$file" 0 1048576
        pair mathlib "$file" 6744548877 4194304 ;;
    *) exit 2 ;;
esac | jq -sce 'if length==6 and ([group_by(.module)[] |
    length==2 and (map([.sha256,.expressions,.ids])|unique|length)==1]|all)
    then . else error("feed_invariance") end'
