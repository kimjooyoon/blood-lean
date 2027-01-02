#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
archive=.build/arena-library/good/mathlib.ndjson.zst
tmp=$(mktemp -d .build/burst/timing.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
digest() { shasum -a 256 "$1" | cut -d' ' -f1; }
key=$(digest "$archive")
test "$key" = "$(jq -er .archive bench/fold/mathlib.json)"
mkfifo "$tmp/input"
for tag in pipe burst burst pipe; do
    exe=.build/$tag/phase
    sha=$(digest "$exe")
    zstd -qdc "$archive" > "$tmp/input" &
    writer=$!
    "$exe" --pass check "$tmp/input" > "$tmp/read" || { wait "$writer" || true; exit 1; }
    wait "$writer"
    test "$sha" = "$(digest "$exe")"
    jq -ce --arg tag "$tag" --arg binary "$sha" '.+{profile:$tag,binary:$binary}' "$tmp/read" >> "$tmp/rows"
done
test "$key" = "$(digest "$archive")"
jq -sce --arg archive "$key" '
    if map(.profile)!=["pipe","burst","burst","pipe"] or
       any(.mode!="check" or .workers!=8 or .checked!=.declarations or .checked<=0 or .read_ns<=0 or .kernel_ns<=0) or
       (map([.declarations,.expressions])|unique|length)!=1 or
       (map(.binary)|unique|length)!=2 or .[0].binary!=.[3].binary or .[1].binary!=.[2].binary
    then error("phase_pair") else
        {official:false,pgo:false,feed:"fifo",archive:$archive,records:.} end' "$tmp/rows"
