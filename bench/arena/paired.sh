#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
mode=$1
rev=$2
board=$3
runner=$4
root=$PWD
stage=$(mktemp -d .build/arena-pair.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
exe=${BEFORE:-.build/arena-peers/blood-lean-$rev}
if test -z "${BEFORE:-}" && ! test -x "$exe"; then
    mkdir -p "$stage/base" .build/arena-peers
    base=.
    if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
        base=$stage/history
        git init -q "$base"
        git -C "$base" fetch -q --depth 1 https://github.com/kimjooyoon/blood-lean.git "$rev"
        test "$(git -C "$base" rev-parse FETCH_HEAD)" = "$rev"
    fi
    git -C "$base" archive "$rev" src scripts package.blood package.lock workspace.blood > "$stage/src.tar"
    tar -xf "$stage/src.tar" -C "$stage/base"
    (
        cd "$stage/base"
        sh scripts/kernel.sh
        mkdir -p .build
        "$root/.tools/blood/blood" build blood_lean.arena.main --release --opt 3 --lto full --offline -o .build/blood-lean-arena
    ) >&2
    mv "$stage/base/.build/blood-lean-arena" "$exe"
fi
input=.build/arena-2027-01-01
if test "$mode" = paired-library; then
    name=${SUITE:-reachability}
    if test "$name" = reachability; then
        sh bench/arena/reachability.sh >&2
        input=.build/arena-reach
    else
        input=$stage/inputs
        sh bench/arena/library.sh "$name" "$input" >&2
    fi
elif test "$mode" = paired; then
    input=${CORPUS_DIR:-.build/arena-extended}
    if test -f "$input/good/init.ndjson.gz"; then
        mkdir -p "$stage/inputs/good/perf"
        for module in init std perf/grind-ring-5 perf/unit-like-eta-fail; do
            gzip -dc "$input/good/$module.ndjson.gz" > "$stage/inputs/good/$module.ndjson"
        done
        input=$stage/inputs
    fi
fi
"$runner" --paired "$board" "$exe" "$input"
