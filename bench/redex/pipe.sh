#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-redex}
case "$profile" in redex|fold|pipe|burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
tool=.build/$profile/arena
input=.build/arena-2027-01-01
good=$input/good/bugs/nat-log2-not-native.ndjson
bad=$input/bad/bad-prelude/forged-bool-swapped-beq-false.ndjson
reject() {
    rc=0
    "$tool" /dev/stdin || rc=$?
    test "$rc" = 1
}
cat "$good" | "$tool" /dev/stdin
head -c 49 "$good" | reject
{ cat "$good"; printf 'n\n'; } | reject
cat "$bad" | reject
