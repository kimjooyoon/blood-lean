#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
file=.build/arena-library/good/mathlib.ndjson.zst
case "$1" in
    digest) zstd -qdc "$file" | shasum -a 256 | cut -d' ' -f1 ;;
    redex|fold)
        work=$(mktemp -d .build/fold/feed.XXXXXXXX)
        trap 'rm -r "$work"' EXIT
        mkfifo "$work/input"
        zstd -qdc "$file" > "$work/input" &
        producer=$!
        rc=0
        /usr/bin/time -l ".build/$1/arena" "$work/input" </dev/null || rc=$?
        wait "$producer"
        exit "$rc" ;;
    *) exit 2 ;;
esac
