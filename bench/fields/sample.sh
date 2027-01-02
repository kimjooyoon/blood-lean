#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=.build/fields
tmp=$(mktemp -d "$out/extra.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
for key in perf/grind-ring-5 perf/unit-like-eta-fail; do
    sh bench/arena/replay-input.sh "$key" "$tmp" >&2
done
for p in ci second; do
    "$out/measure" run ci "$tmp" > "$tmp/$p.json"
    "$out/measure" table "$tmp/$p.json" all > "$tmp/$p.tsv"
    tail -3 "$tmp/$p.tsv" >&2
done
for p in kernel repeat; do "$out/measure" kernel > "$tmp/$p.json"; done
for mode in total pairs; do "$out/measure" kernel pool "$tmp/kernel.json" "$tmp/repeat.json" "$mode" >&2; done
cp "$tmp"/{kernel.json,repeat.json,ci.tsv,second.tsv,ci.json,second.json} "$out/"
