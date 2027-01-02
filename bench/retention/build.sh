#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case ${1:-count} in
    count) profile=frontier ;;
    trial) profile=retention ;;
    *) exit 2 ;;
esac
. bench/scratch/profile.sh
out=.build/retention
p=bench/retention
mkdir -p "$out"
tmp=$(mktemp -d "$out/build.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
git apply --directory="$tmp" -p1 "$p/trace.patch"
cp bench/relay/weigh_main.blood "$p/entry.blood" "$tmp/src/"
cp "$p/retention.blood" "$p/owners.blood" "$p/runs.blood" "$tmp/vendor/leaner/src/"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o count >&2)
mv "$tmp/count" "$out/${1:-count}"
