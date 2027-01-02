#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/retention
out=.build/retention
tmp=$(mktemp -d "$out/owners.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
case ${1:-verify} in
    capture)
        for cmd in count trial; do "$out/$cmd" --capture > "$tmp/$cmd"; done
        jq -sce 'add' "$tmp/count" "$tmp/trial" > "$tmp/owners.json"
        input=$tmp/owners.json ;;
    verify) input=$src/owners.json ;;
    *) exit 2 ;;
esac
"$out/count" "$input" > "$tmp/owned.json"
"$out/trial" "$input" | cmp - "$tmp/owned.json"
jq -sce -f "$src/owners.jq" "$input" "$tmp/owned.json" "$src/report.json" bench/frontier/timing.json > "$tmp/dispatch.json"
if [[ $input == "$src/owners.json" ]]; then
    cmp "$src/owned.json" "$tmp/owned.json"
    cmp "$src/dispatch.json" "$tmp/dispatch.json"
    for change in '.[0].widths[0]=128' '.[0].sha256=""' '.[0].ends[0]=0' '.[0].ends[0]=17' \
                  '.[0].ends[1]=.[0].ends[0]' '.[0].ends|=.[0:-1]' '.[0].ends[0]=999999' '.[0:31]'; do
        jq -c "$change" "$input" > "$tmp/bad.json"
        if "$out/count" "$tmp/bad.json" > "$tmp/result" 2> "$tmp/err"; then exit 1; fi
        test ! -s "$tmp/result"
        grep -Eq '^Owner(Span|Identity|Chunk|Missing|Runs|Slots)$' "$tmp/err"
    done
else
    cat "$tmp/dispatch.json"
    mv "$tmp"/*.json "$out/"
fi
