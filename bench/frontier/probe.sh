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
case "$1" in
    audit)
        cp bench/relay/weigh_main.blood "$tmp/src/"
        cp bench/frontier/audit.blood "$tmp/src/"
        entry=blood_lean.weights.main ;;
    timing)
        entry=blood_lean.lab.main ;;
    *) exit 2 ;;
esac
git apply --directory="$tmp" -p1 "bench/frontier/$1.patch"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build "$entry" --release --opt 2 --offline -o bin >&2)
mv "$tmp/bin" "$out/$1"
