#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=frontier
. bench/scratch/profile.sh
p=bench/shared
out=.build/shared
mkdir -p "$out"
tmp=$(mktemp -d "$out/build.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
git apply --directory="$tmp" -p1 "$p/visit.patch"
cp bench/relay/weigh_main.blood "$p/entry.blood" "$tmp/src/"
cp bench/retention/runs.blood "$p/meter.blood" "$tmp/vendor/leaner/src/"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o meter >&2)
mv "$tmp/meter" "$out/meter"
