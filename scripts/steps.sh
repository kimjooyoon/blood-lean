#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
stage=$(mktemp -d .build/step-tests-XXXXXXXX)
trap 'rm -r "$stage"' EXIT
out="$stage/out"
mkdir "$out"
unset LEAN_PATH
.lake/build/bin/blood-lean-export --steps "$out" > "$out/kernel.ndjson"
.lake/build/bin/kernel-ref --surface "$out/kernel.ndjson" "$out/index.json" > "$out/oracle.json"
.lake/build/bin/kernel-ref --transfers "$out/kernel.ndjson" "$out/index.json" > "$out/pairs.json"
.lake/build/bin/blood-lean-export --step-controls "$out" "" > "$out/controls.json"
test "$(shasum -a 256 "$out/index.json" | cut -d ' ' -f 1)" = "$(cat tests/fixtures/steps.sha256)" || { echo "steps: trace or root drift" >&2; exit 1; }
shasum -a 256 tests/Steps.lean tests/fixtures/step_controls.ndjson tests/fixtures/steps.sha256 > "$out/inputs"
(cd "$out" && shasum -a 256 inputs *.ndjson *.json > sha256)
if test -d .build/step-tests; then rm -r .build/step-tests; fi
mv "$out" .build/step-tests
