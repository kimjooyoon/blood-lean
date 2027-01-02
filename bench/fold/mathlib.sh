#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
file=.build/arena-library/good/mathlib.ndjson.zst
case "$1" in
    digest) zstd -qdc "$file" | shasum -a 256 | cut -d' ' -f1 ;;
    pipe-stdin|burst-stdin|nested-stdin|apart-stdin)
        zstd -qdc "$file" | /usr/bin/time -l ".build/${1%-stdin}/arena" /dev/stdin ;;
    redex|fold|pipe|burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|reserve|congruent|frontier|bounded|scatter|span|horner)
        work=$(mktemp -d ".build/$1/feed.XXXXXXXX")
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
