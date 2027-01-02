#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
kit=$PWD/.tools/blood/blood
profile=${2:-agent}
case "$profile/$1" in agent/*|stream/blood-lean|admission/blood-lean|quotient/blood-lean|redex/blood-lean|fold/blood-lean|pipe/blood-lean|burst/blood-lean|nested/blood-lean|apart/blood-lean|route/blood-lean|route/control|relay/blood-lean|relay/control|pivot/blood-lean|pivot/control|witness/blood-lean|witness/control|trail/blood-lean|trail/control|compose/blood-lean|compose/control|fields/blood-lean|congruent/blood-lean|frontier/blood-lean|bounded/blood-lean) ;; *) exit 2 ;; esac
. bench/scratch/profile.sh
mkdir -p "$out"
stage=$(mktemp -d "$out/agent.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
if test "$1" != counts; then
    verify_hashes agent/wire.sha256
    patch -s -f -F0 -d "$stage" -p1 <agent/wire.patch
    cp agent/transfers.blood "$stage/src/"
    if test "$profile" = pipe || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
        verify_hashes bench/pipe/pages.sha256
        git apply --unidiff-zero --directory="$stage" -p1 bench/pipe/graph.patch
        cp bench/pipe/pages.blood "$stage/src/"
    fi
    if test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
        verify_hashes bench/burst/pages.sha256
        git apply --unidiff-zero --directory="$stage" -p1 bench/burst/graph.patch
        cp bench/burst/pages.blood "$stage/src/burst_pages.blood"
    fi
    if test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
        verify_hashes bench/nested/pages.sha256
        git apply --unidiff-zero --directory="$stage" -p1 bench/nested/graph.patch
        cp bench/nested/pages.blood "$stage/src/nested_pages.blood"
    fi
    if test "$profile" = apart || test "$profile" = route; then
        verify_hashes bench/apart/pages.sha256
        git apply --unidiff-zero --directory="$stage" -p1 bench/apart/graph.patch
        cp bench/apart/pages.blood "$stage/src/apart_pages.blood"
    fi
    if test "$profile" = route; then
        verify_hashes bench/route/pages.sha256
        git apply --unidiff-zero --directory="$stage" -p1 bench/route/graph.patch
        cp bench/route/pages.blood "$stage/src/route_pages.blood"
        verify_hashes bench/lens/agent.sha256
        git apply --unidiff-zero --directory="$stage" -p1 bench/lens/agent.patch
        cp bench/lens/replay.blood "$stage/src/"
        if test "$1" != control; then
            git apply --unidiff-zero --directory="$stage" -p1 bench/lens/slots.patch
        fi
        if test "$target_profile" = relay || test "$target_profile" = pivot || test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = fields || test "$with_congruence" = yes; then
            verify_hashes bench/relay/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/relay/graph.patch
            cp bench/relay/pages.blood "$stage/src/relay_pages.blood"
        fi
        if test "$target_profile" = pivot || test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = fields || test "$with_congruence" = yes; then
            verify_hashes bench/pivot/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/pivot/graph.patch
            cp bench/pivot/pages.blood "$stage/src/pivot_pages.blood"
        fi
        if test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = fields || test "$with_congruence" = yes; then
            verify_hashes bench/witness/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/witness/graph.patch
            cp bench/witness/pages.blood "$stage/src/witness_pages.blood"
        fi
        if test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = fields || test "$with_congruence" = yes; then
            verify_hashes bench/trail/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/trail/graph.patch
            cp bench/trail/pages.blood "$stage/src/trail_pages.blood"
        fi
        if test "$target_profile" = compose || test "$target_profile" = fields || test "$with_congruence" = yes; then
            verify_hashes bench/compose/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/compose/graph.patch
            cp bench/compose/pages.blood "$stage/src/compose_pages.blood"
        fi
        if test "$target_profile" = fields || test "$with_congruence" = yes; then
            verify_hashes bench/fields/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/fields/graph.patch
            cp bench/fields/pages.blood "$stage/src/fields_pages.blood"
        fi
        if test "$with_congruence" = yes; then
            verify_hashes bench/congruent/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/congruent/graph.patch
            cp bench/congruent/pages.blood "$stage/src/congruent_pages.blood"
        fi
        if test "$target_profile" = frontier || test "$target_profile" = bounded; then
            verify_hashes bench/frontier/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/frontier/graph.patch
            cp bench/frontier/pages.blood "$stage/src/frontier_pages.blood"
        fi
        if test "$target_profile" = bounded; then
            verify_hashes bench/bounded/pages.sha256
            git apply --unidiff-zero --directory="$stage" -p1 bench/bounded/graph.patch
            cp bench/bounded/pages.blood "$stage/src/bounded_pages.blood"
        fi
    fi
fi
case "$1" in
    blood-lean|control) entry=blood_lean.main ;;
    counts)
        entry=blood_lean.fusion.main
        patch -s -f -F0 -d "$stage/vendor/leaner" -p1 <agent/observe.patch
        cp agent/counts.blood "$stage/vendor/leaner/src/fusion.blood"
        cp agent/count_main.blood "$stage/src/entry2.blood"
        cp agent/count_cli.blood "$stage/src/fusion.blood" ;;
    probe) entry=blood_lean.transfers.main; cp agent/batch.blood agent/probe.blood agent/entry.blood "$stage/src/" ;;
    *) exit 2 ;;
esac
(cd "$stage" && "$kit" build "$entry" --release --opt 3 --lto full --offline -o bin)
mv "$stage/bin" "$out/$1"
