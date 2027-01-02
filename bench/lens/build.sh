#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=route
. bench/scratch/profile.sh
mkdir -p .build/lens
tmp=$(mktemp -d .build/lens/build.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
verify_hashes bench/lens/input.sha256
case "${1:-probe}" in
    probe)
        git apply --unidiff-zero --directory="$tmp" -p1 bench/lens/count.patch
        cp bench/lens/probe.blood "$tmp/vendor/leaner/src/"
        pin=$PWD/bench/lens/applied.sha256
        cp bench/lens/work.blood bench/lens/driver.blood "$tmp/src/"
        module=lens ;;
    clock)
        pin=$PWD/bench/lens/clock.sha256
        cp bench/lens/time.blood bench/lens/clock.blood bench/lens/process.blood "$tmp/src/"
        module=clock ;;
    *) exit 2 ;;
esac
kit=$PWD/.tools/blood/blood
(cd "$tmp" && verify_hashes "$pin" && "$kit" build blood_lean.$module.main --release --opt 2 --offline -o probe)
mv "$tmp/probe" ".build/lens/${1:-probe}"
