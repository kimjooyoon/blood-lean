#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case $1 in
    reference) profile=bounded ;;
    collision|probe) profile=horner ;;
    *) exit 2 ;;
esac
. bench/scratch/profile.sh
p=bench/horner
dest=.build/horner
mkdir -p "$dest"
tmp=$(mktemp -d "$dest/probe.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
cp bench/relay/weigh_main.blood "$tmp/src/"
if [[ $1 == collision ]]; then
    cp "$p/entry.blood" "$tmp/src/"
    cp "$p/table.blood" "$tmp/vendor/leaner/src/"
else
    cp bench/shared/entry.blood "$tmp/src/"
    cp bench/shared/meter.blood bench/retention/runs.blood "$tmp/vendor/leaner/src/"
    git apply --directory="$tmp" -p1 bench/shared/visit.patch
    git apply --directory="$tmp" -p1 "$p/probes.patch"
fi
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o run >&2)
mv "$tmp/run" "$dest/$1"
