#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
mode=${1:-pgo}
case "$mode" in
    pgo) dir=round ;;
    rows|agent|stream|admission|redex|fold|pipe|burst|nested|apart|route) dir=$mode ;;
    *) exit 2 ;;
esac
git diff --quiet HEAD --
test -z "$(git ls-files --others --exclude-standard -- src scripts bench/arena bench/round bench/scratch bench/rows bench/packed bench/dispatch bench/stride bench/stream bench/admission bench/redex bench/fold bench/pipe bench/burst bench/nested bench/apart bench/route agent)"
rev=$(git rev-parse --verify HEAD)
cat <<EOF
description: |
  blood-lean is an agent-oriented Lean export checker written in Blood.
  Its kernel builds on CarterT27/leaner-public at 7b656ced. It adds shared
  closures, bounded recomputation of large naturals and parallel scheduling
  based on expression counts. It checks every declaration, allows typed
  axioms for the Arena and rechecks inconclusive fast results by substitution.
  The build profiles a fixed export from the project's Golden.lean tests.
version: "$(printf '%.12s' "$rev")"
language: blood
url: https://github.com/kimjooyoon/blood-lean
ref: main
rev: $rev
build: sh bench/arena/build.sh $mode
run: exec .build/$dir/arena "\$IN"
threads: 8
EOF
