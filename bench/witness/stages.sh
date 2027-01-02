#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=witness
. bench/scratch/profile.sh
mkdir -p "$out"
stage=$(mktemp -d "$out/stages.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
cp bench/witness/stages.blood bench/witness/stage_main.blood "$stage/src/"
kit=$PWD/.tools/blood/blood
(cd "$stage"; "$kit" build blood_lean.stages.main --release --opt 3 --lto full --offline -o measure)
mv "$stage/measure" "$out/stages"
