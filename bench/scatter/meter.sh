#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-scatter}
case "$profile:${1:-meter}" in scatter:meter|scatter:negatives|span:negatives|horner:negatives) ;; *) exit 2 ;; esac
. bench/scratch/profile.sh
p=bench/scatter
mkdir -p "$out"
tmp=$(mktemp -d "$out/meter.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
kit=$PWD/.tools/blood/blood
case ${1:-meter} in
    negatives)
        cp "$p/negatives.blood" "$p/negative_main.blood" "$tmp/src/"
        (cd "$tmp" && "$kit" build blood_lean.negatives.main --release --opt 1 --offline -o negatives >&2)
        mv "$tmp/negatives" "$out/negatives"
        exit 0 ;;
    meter) ;;
    *) exit 2 ;;
esac
git apply --directory="$tmp" -p1 bench/retention/trace.patch
cp bench/retention/retention.blood "$p/mapping.blood" "$tmp/vendor/leaner/src/"
git apply --directory="$tmp" -p1 "$p/meter.patch"
cp bench/relay/weigh_main.blood "$p/entry.blood" "$tmp/src/"
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o meter >&2)
mv "$tmp/meter" "$out/meter"
