#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
kit=$PWD/.tools/blood/blood
profile=agent
. bench/scratch/profile.sh
mkdir -p "$out"
stage=$(mktemp -d "$out/agent.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
verify_hashes agent/wire.sha256
patch -s -f -F0 -d "$stage" -p1 <agent/wire.patch
cp agent/transfers.blood "$stage/src/"
case "$1" in
    blood-lean) entry=blood_lean.main ;;
    probe) entry=blood_lean.transfers.main; cp agent/probe.blood agent/entry.blood "$stage/src/" ;;
    *) exit 2 ;;
esac
(cd "$stage" && "$kit" build "$entry" --release --opt 3 --lto full --offline -o bin)
mv "$stage/bin" "$out/$1"
