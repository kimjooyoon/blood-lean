#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=rows
. bench/scratch/profile.sh
kit=$PWD/.tools/blood/blood
profdata=$(xcrun --find llvm-profdata)
mkdir -p "$out"
tmp=$(mktemp -d "$out/repeat.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/input"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/input" | shasum -a 256 -c -s
(
    cd "$tmp"
    build() {
        "$kit" build blood_lean.arena.main --release --opt 3 --lto full --offline "$@"
    }
    hash() { shasum -a 256 "$1" | cut -d' ' -f1; }
    mkdir raw
    build --pgo generate="$PWD/raw" -o train >&2
    for run in a b; do
        LLVM_PROFILE_FILE="$PWD/raw/$run.profraw" ./train input
        "$profdata" merge -o "$run.profdata" "raw/$run.profraw"
        "$profdata" show --counts --all-functions "$run.profdata" > "$run.counts"
    done
    for run in first second; do
        build --pgo use="$PWD/a.profdata" -o kernel >log 2>&1 || { cat log >&2; exit 1; }
        awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' log
        ./kernel input
        mv kernel "$run"
    done
    cmp first second >&2
    same=false
    if cmp -s a.counts b.counts; then same=true; fi
    jq -cn --arg a "$(hash a.profdata)" --arg b "$(hash b.profdata)" --arg binary "$(hash first)" \
        --argjson same "$same" '{training_runs:2,profiles:[$a,$b],equal_counts:$same,builds_from_first:2,identical:true,binary:$binary}'
)
mv "$tmp/a.profdata" "$out/repeat.profdata"
mv "$tmp/first" "$out/repeat-arena"
