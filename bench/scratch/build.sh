#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
kit=${3:-$PWD/.tools/blood/blood}
profile="${2:-scratch}"
. bench/scratch/profile.sh
mkdir -p "$out"
tmp=$(mktemp -d "$out/$1.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
case "$1" in
    measure)
        case "$profile" in stream|admission|quotient) src=bench/$profile ;; esac
        cp bench/arena/*.blood bench/round/compare.blood bench/round/delta_ci.blood "$src/trial_profile.blood" bench/scratch/entry.blood bench/scratch/measure.blood bench/scratch/recheck.blood "$tmp/src/"
        if test "$profile" = stream || test "$profile" = admission || test "$profile" = quotient; then
            if test "$profile" = quotient; then
                git apply --unidiff-zero --directory="$tmp" -p1 bench/admission/controls.patch
            fi
            git apply --unidiff-zero --directory="$tmp" -p1 < "$src/controls.patch"
            pin=$PWD/$src/controls.sha256
            (cd "$tmp" && verify_hashes "$pin")
        fi
        entry=blood_lean.scratch.main ;;
    *)
        apply_kernel "$tmp"
        case "$1" in
            arena)
                mkdir -p "$tmp/bench/round"
                cp bench/round/profile.sh bench/round/Golden.ndjson.gz "$tmp/bench/round/"
                profdata=${4:-$(xcrun --find llvm-profdata)}
                (cd "$tmp" && sh bench/round/profile.sh "$kit" "$profdata")
                mv "$tmp/.build/round/arena" "$out/$1"
                exit 0 ;;
            audit)
                if test "$profile" = quotient; then src=bench/quotient; fi
                cp bench/scratch/audit.blood "$tmp/vendor/leaner/src/"
                if test "$profile" != scratch; then
                    cp "$src/collisions.blood" "$tmp/vendor/leaner/src/"
                fi
                cp "$src/test.blood" "$tmp/src/"
                entry=blood_lean.growth.main ;;
            cli)
                (cd "$tmp" && "$kit" build --release --opt 3 --lto full --offline -o bin)
                mv "$tmp/bin" "$out/$1"
                exit 0 ;;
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
