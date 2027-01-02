#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-bounded}
case "$profile" in bounded|scatter|span|horner) ;; *) exit 2 ;; esac
. bench/scratch/profile.sh
p=bench/bounded
mkdir -p "$out"
tmp=$(mktemp -d "$out/probe.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
git apply --directory="$tmp" -p1 "$p/audit.patch"
cp bench/fields/counts.blood bench/relay/weigh_main.blood "$tmp/src/"
cp "$p/audit.blood" "$tmp/vendor/leaner/src/"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o audit >&2)
mv "$tmp/audit" "$out/audit"
