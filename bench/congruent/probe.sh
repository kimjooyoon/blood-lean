#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-congruent}
case "$profile" in congruent|frontier|bounded) ;; *) exit 2 ;; esac
. bench/scratch/profile.sh
mkdir -p "$out"
tmp=$(mktemp -d "$out/probe.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
cp bench/relay/{weigh,weigh_main}.blood "$tmp/src/"
case "$1" in
    replay)
        cp bench/fields/counts.blood "$tmp/src/weigh.blood"
        git apply --directory="$tmp" -p1 bench/congruent/replay.patch
        cp bench/congruent/replay.blood "$tmp/vendor/leaner/src/" ;;
    weights|counters)
        git apply --directory="$tmp" -p1 bench/relay/weights.patch
        cp bench/relay/weights.blood "$tmp/vendor/leaner/src/"
        if [[ $1 == counters ]]; then git apply --directory="$tmp" -p1 bench/congruent/counters.patch; fi ;;
    *) exit 2 ;;
esac
kit=$PWD/.tools/blood/blood
(cd "$tmp" && "$kit" build blood_lean.weights.main --release --opt 2 --offline -o bin >&2)
mv "$tmp/bin" "$out/$1"
