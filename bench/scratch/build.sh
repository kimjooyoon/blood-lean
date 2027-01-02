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
        case "$profile" in stream|admission|quotient|redex|fold|burst|nested|apart|route) src=bench/$target_profile ;; esac
        cp bench/arena/*.blood bench/round/compare.blood bench/round/delta_ci.blood bench/scratch/entry.blood bench/scratch/measure.blood bench/scratch/recheck.blood "$tmp/src/"
        case "$profile" in
            redex|fold|burst|nested|apart|route) sed "s/quotient/$target_profile/g" bench/quotient/trial_profile.blood > "$tmp/src/trial_profile.blood" ;;
            *) cp "$src/trial_profile.blood" "$tmp/src/" ;;
        esac
        if test "$profile" = stream || test "$profile" = admission || test "$profile" = quotient || test "$profile" = redex || test "$profile" = fold || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
            if test "$profile" = quotient || test "$profile" = redex || test "$profile" = fold || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
                git apply --unidiff-zero --directory="$tmp" -p1 bench/admission/controls.patch
            fi
            controls=$src/controls.patch
            if test "$profile" = redex || test "$profile" = fold || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then controls=bench/quotient/controls.patch; fi
            git apply --unidiff-zero --directory="$tmp" -p1 < "$controls"
            if test "$profile" = fold || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
                previous=redex
                constant=REDEX_REV
                if test "$target_profile" = scatter || test "$target_profile" = span || test "$target_profile" = horner; then
                    previous=bounded
                    constant=BOUNDED_REV
                elif test "$target_profile" = retention || test "$target_profile" = bounded; then
                    previous=frontier
                    constant=FRONTIER_REV
                elif test "$target_profile" = frontier; then
                    previous=congruent
                    constant=CONGRUENT_REV
                elif test "$target_profile" = reserve || test "$with_congruence" = yes; then
                    previous=fields
                    constant=FIELDS_REV
                elif test "$target_profile" = prefilter || test "$target_profile" = fields; then
                    previous=compose
                    constant=COMPOSE_REV
                elif test "$target_profile" = compose; then
                    previous=trail
                    constant=TRAIL_REV
                elif test "$target_profile" = trail; then
                    previous=witness
                    constant=WITNESS_REV
                elif test "$target_profile" = witness; then
                    previous=pivot
                    constant=PIVOT_REV
                elif test "$target_profile" = pivot; then
                    previous=relay
                    constant=RELAY_REV
                elif test "$target_profile" = relay; then
                    previous=route
                    constant=ROUTE_REV
                elif test "$profile" = route; then
                    previous=apart
                    constant=APART_REV
                elif test "$profile" = apart; then
                    previous=nested
                    constant=NESTED_REV
                elif test "$profile" = nested; then
                    previous=burst
                    constant=BURST_REV
                elif test "$profile" = burst; then
                    previous=fold
                    constant=FOLD_REV
                fi
                for f in "$tmp/src/recheck.blood" "$tmp/src/measure.blood" "$tmp/src/trial_profile.blood"; do
                    sed -e "s/admission/$previous/g" -e "s/ADMISSION_REV/$constant/g" "$f" > "$tmp/control"
                    mv "$tmp/control" "$f"
                done
            fi
            if test "$target_profile" = compose || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
                sed -e "s/\"compose\"/\"$target_profile\"/g" -e "s/\"trail\"/\"$previous\"/g" bench/compose/visit_pairs.blood > "$tmp/src/visit_pairs.blood"
                git apply --unidiff-zero --directory="$tmp" -p1 bench/compose/paired.patch
            fi
            if test "$profile" = fold; then
                cp bench/fold/impact.blood "$tmp/src/"
                git apply --unidiff-zero --directory="$tmp" -p1 bench/fold/impact.patch
            fi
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
                if { test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; } && test "$(uname -sm)" = "Darwin arm64"; then
                    verify_hashes bench/witness/profile.sha256
                    git apply --directory="$tmp" -p1 bench/witness/profile.patch
                fi
                profdata=${4:-$(xcrun --find llvm-profdata)}
                training=$profile
                if test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then training=burst; fi
                (cd "$tmp" && sh bench/round/profile.sh "$kit" "$profdata" arena "$training")
                mv "$tmp/.build/round/arena" "$out/$1"
                exit 0 ;;
            smoke)
                test "$profile" = nested || test "$profile" = apart || test "$profile" = route
                entry=blood_lean.lab.main ;;
            shadow)
                test "$profile" = apart || test "$profile" = route
                git apply --unidiff-zero --directory="$tmp" -p1 bench/apart/audit.patch
                cp bench/apart/audit_*.blood "$tmp/src/"
                entry=blood_lean.apart_test.main ;;
            descriptor)
                test "$profile" = pipe
                cp bench/pipe/test.blood "$tmp/src/"
                entry=blood_lean.descriptor.main ;;
            audit)
                case "$profile" in quotient|redex|fold) src=bench/$profile ;; esac
                cp bench/scratch/audit.blood "$tmp/vendor/leaner/src/"
                if test "$profile" != scratch; then
                    cp "$src/collisions.blood" "$tmp/vendor/leaner/src/"
                fi
                if test "$profile" = fold; then cp bench/redex/collisions.blood "$tmp/vendor/leaner/src/redex.blood"; fi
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
