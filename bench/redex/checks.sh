#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=${1:-redex}
case "$profile" in redex|fold) ;; *) exit 2 ;; esac
out=.build/$profile
d=bench/$profile
tmp=$(mktemp -d "$out/checks.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
sh bench/scratch/check.sh "$profile" > "$tmp/archive"
sh agent/test.sh "$profile" > "$tmp/tools"
"$out/audit" > "$tmp/audit"
cmp "$tmp/audit" "$d/audit.json"
jq -sce --arg arena "$(sha "$out/arena")" --arg lab "$(sha "$out/lab-trial")" \
  --arg cli "$(sha "$out/blood-lean")" '
    . as [$archive,$tools,$semantic,$audit] |
    $archive+{lab:$lab,arena:$arena,cli:$cli,tools:$tools,audit:$audit,
       matched:$semantic.matched,accepted:$semantic.accepted,rejected:$semantic.rejected,
       universal_equivalence:$semantic.universal_equivalence}
  ' "$tmp/archive" "$tmp/tools" bench/semantics.json "$tmp/audit"
