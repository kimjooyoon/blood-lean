#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
name=$1
dir=$2
case "$name" in
    init|std|perf/grind-ring-5|perf/unit-like-eta-fail)
        mkdir -p "$dir/good/perf"
        if test -f ".build/arena-extended/good/$name.ndjson.gz"; then
            gzip -dc ".build/arena-extended/good/$name.ndjson.gz" > "$dir/good/$name.ndjson"
        else
            cp ".build/arena-extended/good/$name.ndjson" "$dir/good/$name.ndjson"
        fi ;;
    reachability)
        mkdir -p "$dir/good"
        cp .build/arena-reach/good/reachability.ndjson "$dir/good/reachability.ndjson" ;;
    mathlib|cedar|con-leche|cslib|navier-stokes-euler)
        exec sh bench/arena/library.sh "$name" "$dir" ;;
    *) exit 2 ;;
esac
