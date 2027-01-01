#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
stage=$(mktemp -d .build/surface-XXXXXXXX)
trap 'rm -r "$stage"' EXIT
out="$stage/out"
mkdir "$out"
unset LEAN_PATH
.lake/build/bin/blood-lean-export --surface "$out" > "$out/kernel.ndjson"
.lake/build/bin/kernel-ref --surface "$out/kernel.ndjson" "$out/index.json" > "$out/oracle.json"
.lake/build/bin/kernel-ref --transfers "$out/kernel.ndjson" "$out/index.json" > "$out/pairs.json"
.lake/build/bin/blood-lean-export --controls "$out" "" > "$out/controls.json"
shasum -a 256 tests/Surface.lean tests/fixtures/diagnostics.ndjson tests/fixtures/parser.ndjson tests/fixtures/surface.json > "$out/inputs"
(cd "$out" && shasum -a 256 inputs *.ndjson *.json > sha256)
if test -d .build/surface; then rm -r .build/surface; fi
mv "$out" .build/surface
