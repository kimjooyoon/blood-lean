#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
git diff --quiet HEAD --
test -z "$(git ls-files --others --exclude-standard -- src scripts bench/arena)"
rev=$(git rev-parse --verify HEAD)
cat <<EOF
description: |
  blood-lean is an agent-oriented Lean export checker written in Blood.
  Its kernel builds on CarterT27/leaner-public at 7b656ced. It adds shared
  closures, bounded recomputation of large naturals and parallel scheduling
  based on expression counts. It checks every declaration, allows typed
  axioms for the Arena and rechecks inconclusive fast results by substitution.
version: "$(printf '%.12s' "$rev")"
language: blood
url: https://github.com/kimjooyoon/blood-lean
ref: main
rev: $rev
build: sh bench/arena/build.sh
run: exec .build/blood-lean-arena "\$IN"
threads: 8
EOF
