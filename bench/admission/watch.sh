#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=admission
. bench/scratch/profile.sh
kit=$PWD/.tools/blood/blood
mkdir -p "$out"
stage=$(mktemp -d "$out/watch.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
git apply --unidiff-zero --directory="$stage" -p1 bench/admission/watch.patch
cp bench/admission/history.blood "$stage/vendor/leaner/src/"
cp bench/locality/common.blood bench/admission/watch.blood bench/admission/entry.blood "$stage/src/"
(cd "$stage" && "$kit" build blood_lean.admission.main --release --opt 2 --offline -o bin)
mv "$stage/bin" "$out/watch"
