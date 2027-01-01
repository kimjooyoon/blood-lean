#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
stage=$(mktemp -d .build/gold-XXXXXXXX)
trap 'rm -r "$stage"' EXIT
mkdir "$stage/out"
.lake/build/bin/blood-lean-export --golden "$stage/out" > "$stage/out/kernel.ndjson"
.lake/build/bin/kernel-ref --golden "$stage/out/kernel.ndjson" > "$stage/out/oracle.json"
.lake/build/bin/kernel-ref --transfers "$stage/out/kernel.ndjson" "$stage/out/index.json" > "$stage/out/pairs.json"
shasum -a 256 tests/Golden.lean | cut -d ' ' -f 1 > "$stage/out/source"
(cd "$stage/out" && shasum -a 256 kernel.ndjson index.json usage.json source oracle.json pairs.json commands.json witnesses.json command.ndjson term.ndjson tactic.ndjson > sha256)
rm -rf .build/golden
mv "$stage/out" .build/golden
