#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=frontier
. bench/scratch/profile.sh
mkdir -p "$out"
tmp=$(mktemp -d "$out/probe.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
probe=$1
case "$1" in
    audit)
        cp bench/relay/weigh_main.blood "$tmp/src/"
        cp bench/frontier/audit.blood "$tmp/src/"
        entry=blood_lean.weights.main ;;
    timing|attempts|extended)
        entry=blood_lean.lab.main
        if [[ $1 == extended ]]; then
            probe=attempts
            src=$tmp/vendor/leaner/src/hc.blood
            test "$(grep -c -F 'if h.retry_depth { 16_384u64 }' "$src")" = 1
            sed 's/if h.retry_depth { 16_384u64 }/if h.retry_depth { 24_576u64 }/' "$src" > "$tmp/extended"
            mv "$tmp/extended" "$src"
        fi ;;
    *) exit 2 ;;
esac
git apply --directory="$tmp" -p1 "bench/frontier/$probe.patch"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build "$entry" --release --opt 2 --offline -o bin >&2)
mv "$tmp/bin" "$out/$1"
