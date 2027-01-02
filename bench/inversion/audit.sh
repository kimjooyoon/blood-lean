#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-bounded}
case "$profile" in bounded|scatter|span|horner) ;; *) exit 2 ;; esac
. bench/scratch/profile.sh
p=bench/inversion
dir=.build/inversion
if [[ $target_profile != bounded ]]; then dir=$out; fi
mkdir -p "$dir"
tmp=$(mktemp -d "$dir/audit.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
cp bench/fields/counts.blood bench/relay/weigh_main.blood "$tmp/src/"
cp "$p/masks.blood" "$tmp/vendor/leaner/src/"
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 1 --offline -o masks >&2)
mv "$tmp/masks" "$dir/masks"
