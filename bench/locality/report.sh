#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/locality
plans=${3:-$dir/plans.json}
case "$1" in golden|surface|step-tests|public) full=false ;; *) full=true ;; esac
digests=$(jq -c '.[]' "$plans" | while IFS= read -r row; do
    printf '%s\n' "$row" | shasum -a 256 | cut -d' ' -f1
done | jq -Rsc 'split("\n")[:-1]')
stack=$(shasum -a 256 bench/stream/input.sha256 | cut -d' ' -f1)
jq -sce --arg key "$1" --arg stack "$stack" --argjson digests "$digests" \
    --argjson need_all "${4:-$full}" --slurpfile plans "$plans" --slurpfile pins tests/fixtures/semantics.json \
    --slurpfile context "$dir/context.json" --slurpfile schedule bench/scheduling.json \
    -f "$dir/report.jq" "${2:-$dir/samples.json}"
