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
        case "$profile" in stream|admission|quotient|redex) src=bench/$profile ;; esac
        cp bench/arena/*.blood bench/round/compare.blood bench/round/delta_ci.blood bench/scratch/entry.blood bench/scratch/measure.blood bench/scratch/recheck.blood "$tmp/src/"
        case "$profile" in
            redex) sed 's/quotient/redex/g' bench/quotient/trial_profile.blood > "$tmp/src/trial_profile.blood" ;;
            *) cp "$src/trial_profile.blood" "$tmp/src/" ;;
        esac
        if test "$profile" = stream || test "$profile" = admission || test "$profile" = quotient || test "$profile" = redex; then
            if test "$profile" = quotient || test "$profile" = redex; then
                git apply --unidiff-zero --directory="$tmp" -p1 bench/admission/controls.patch
            fi
            controls=$src/controls.patch
            if test "$profile" = redex; then controls=bench/quotient/controls.patch; fi
            git apply --unidiff-zero --directory="$tmp" -p1 < "$controls"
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
                case "$profile" in quotient|redex) src=bench/$profile ;; esac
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
