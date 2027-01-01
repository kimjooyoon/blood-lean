#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
kit=$PWD/.tools/blood/blood
out=.build/scratch
mkdir -p "$out"
tmp=$(mktemp -d "$out/$1.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
case "$1" in
    measure)
        cp bench/arena/*.blood bench/round/compare.blood bench/round/delta_ci.blood bench/scratch/entry.blood bench/scratch/measure.blood bench/scratch/recheck.blood "$tmp/src/"
        entry=blood_lean.scratch.main ;;
    *)
        (cd vendor/leaner && shasum -a 256 -c -s ../../bench/scratch/kernel.sha256)
        patch -s -f -F0 -d "$tmp/vendor/leaner" -p1 < bench/scratch/growth.patch
        case "$1" in
            arena)
                mkdir -p "$tmp/bench/round"
                cp bench/round/profile.sh bench/round/Golden.ndjson.gz "$tmp/bench/round/"
                (cd "$tmp" && sh bench/round/profile.sh "$kit" "$(xcrun --find llvm-profdata)")
                mv "$tmp/.build/round/arena" "$out/$1"
                exit 0 ;;
            audit)
                cp bench/scratch/audit.blood "$tmp/vendor/leaner/src/"
                cp bench/scratch/test.blood "$tmp/src/"
                entry=blood_lean.growth.main ;;
            binders)
                cp bench/binders/inspect.blood "$tmp/vendor/leaner/src/"
                for file in bench/binders/*.blood; do
                    if test "$file" != bench/binders/inspect.blood; then cp "$file" "$tmp/src/"; fi
                done
                entry=blood_lean.binders.main ;;
            *) exit 2 ;;
        esac ;;
esac
(cd "$tmp" && "$kit" build "$entry" --release --opt 1 --offline -o bin)
mv "$tmp/bin" "$out/$1"
