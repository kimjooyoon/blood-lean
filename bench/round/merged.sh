#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/round/merged.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
first=53167043392
second=53213064416
for n in "$first" "$second"; do
    file=.build/round/site-$n.json
    if test -f "$file"; then continue; fi
    if test "$n" = "$first" && test -f .build/arena-published/results.json &&
        .build/round/compare merged-control .build/arena-published/results.json >/dev/null 2>&1; then
        cp .build/arena-published/results.json "$tmp/$n.json"
    else
        gh run download "$n" --repo leanprover/lean-kernel-arena --name site-results --dir "$tmp/$n"
        mv "$tmp/$n/results.json" "$tmp/$n.json"
    fi
    if test "$n" = "$first"; then
        .build/round/compare merged-control "$tmp/$n.json" >/dev/null
    else
        .build/round/compare merged ".build/round/site-$first.json" "$tmp/$n.json" > "$tmp/check.json"
        .build/round/compare merged-table "$tmp/check.json" >/dev/null
    fi
    mv "$tmp/$n.json" "$file"
done
.build/round/compare "${1:-merged}" ".build/round/site-$first.json" ".build/round/site-$second.json"
