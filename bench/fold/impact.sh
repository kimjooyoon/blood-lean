#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
out=.build/fold
data=bench/fold/ci.json
tmp=$(mktemp -d "$out/impact.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
check() {
    "$out/measure" table "$1" impact > "$tmp/got"
    jq -ce '
        def trace($k):
          [.cases[] | {name,before:(.before[$k]|sort|.[1]),after:(.after[$k]|sort|.[1])}] as $xs |
          ($xs | max_by((.before-.after)|abs) | (.before-.after)|abs) as $peak |
          ($xs | map(select(((.before-.after)|abs)==$peak)) | first) as $p |
          $p + {other_before:(($xs|map(.before)|add)-$p.before),
                other_after:(($xs|map(.after)|add)-$p.after),
                improved:($xs|map(select(.before>.after))|length),
                regressed:($xs|map(select(.before<.after))|length)};
        {cases:(.cases|length),wall_ns:trace("wall_ns"),instructions:trace("instructions")}' "$1" > "$tmp/want"
    cmp "$tmp/got" "$tmp/want"
}
check "$data"
for mutation in '.cases[].after |= (.instructions=[1,1,1] | .wall_ns=[2,2,2])' \
    '.cases[] |= (.after.instructions=.before.instructions | .after.wall_ns=.before.wall_ns)' \
    '.cases[].after |= (.instructions=[9999999999999,9999999999999,9999999999999] | .wall_ns=[180000000000,180000000000,180000000000])'; do
    jq -c "$mutation" "$data" > "$tmp/fixture"
    check "$tmp/fixture"
done
jq -c '.cases[-1].after.exit[2]=77' "$data" > "$tmp/bad"
if "$out/measure" table "$tmp/bad" impact > "$tmp/got" 2> "$tmp/err"; then exit 1; fi
test ! -s "$tmp/got"
grep -qx scratch_runs "$tmp/err"
