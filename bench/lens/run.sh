#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
bin=.build/lens/probe
scope=${1:-wtn}
tmp=$(mktemp -d .build/lens/measure.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
case "$scope" in
    wtn)
        modules=(Chain Budget)
        shasum -a 256 -c -s bench/lens/wtn.sha256 ;;
    mathlib)
        modules=(Mathlib)
        archive=.build/arena-library/good/mathlib.ndjson.zst
        sha=$(jq -er '.archive' bench/route/mathlib.json)
        printf '%s  %s\n' "$sha" "$archive" | shasum -a 256 -c -s
        test "$(bash bench/fold/mathlib.sh digest)" = "$(jq -er .sha256 bench/route/mathlib.json)" ;;
    *) exit 2 ;;
esac
run() {
    if [[ $scope == wtn ]]; then
        "$bin" wtn "$1" ".build/wtn/$module.ndjson"
    else
        zstd -qdc "$archive" | "$bin" arena "$1" /dev/stdin
    fi
}
for module in "${modules[@]}"; do
    if [[ $scope == wtn ]]; then
        digest=$(shasum -a 256 ".build/wtn/$module.ndjson" | cut -d' ' -f1)
    else
        digest=$(jq -er '.sha256' bench/route/mathlib.json)
    fi
    for n in 2 4 6 8; do
        run "$n" > "$tmp/$n"
        run "$n" | cmp - "$tmp/$n"
    done
    jq -sce --arg module "$module" --arg digest "$digest" \
       '{module:$module,sha256:$digest,repeat:2,results:.}' "$tmp/"{2,4,6,8}
done | jq -sce '.'
