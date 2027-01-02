#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=stream
. bench/scratch/profile.sh
dir=bench/locality
bin=.build/locality
mkdir -p "$bin"
stage=$(mktemp -d "$bin/build.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
cp "$dir/common.blood" "$stage/src/plan_input.blood"
case "$1" in
    meter)
        git apply --unidiff-zero --directory="$stage" -p1 "$dir/count.patch"
        cp "$dir/locality.blood" "$dir/partition.blood" "$stage/vendor/leaner/src/"
        git apply --unidiff-zero --directory="$stage" -p1 "$dir/mcp.patch"
        cp "$dir/session.blood" "$stage/src/locality_session.blood"
        cp "$dir/cli.blood" "$stage/src/locality.blood"
        cp "$dir/main.blood" "$stage/src/locality_main.blood"
        entry=locality
        opt=2 ;;
    race)
        git apply --unidiff-zero --directory="$stage" -p1 "$dir/timing.patch"
        cp "$dir/ranges.blood" "$stage/vendor/leaner/src/"
        cp "$dir/run.blood" "$dir/run_main.blood" "$stage/src/"
        entry=locality_run
        opt=3 ;;
    *) exit 2 ;;
esac
kit=$PWD/.tools/blood/blood
(cd "$stage" && "$kit" build "blood_lean.$entry.main" --release --opt "$opt" --offline -o bin)
mv "$stage/bin" "$bin/$1"
