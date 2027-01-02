#!/bin/bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
profile=${1:-burst}
case "$profile" in burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
tmp=$(mktemp -d .build/$profile/boundary.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
exe=.build/$profile/arena
good=tests/fixtures/identity.ndjson
block=1048576
length() { wc -c < "$1" | tr -d ' '; }
check() {
    local expected=$1 file=$2 mode code
    for mode in pool serial; do
        local -a args=("$exe")
        if [[ $mode == serial ]]; then args+=(--serial); fi
        code=0
        "${args[@]}" "$file" || code=$?
        test "$code" = "$expected"
        code=0
        cat "$file" | "${args[@]}" /dev/stdin || code=$?
        test "$code" = "$expected"
    done
}
n=$(length "$good")
for delta in -1 0 1; do
    { printf '%*s' "$((block - n + delta))" ''; cat "$good"; } > "$tmp/doc"
    test "$(length "$tmp/doc")" = "$((block + delta))"
    check 0 "$tmp/doc"
    { cat "$tmp/doc"; printf '{'; } > "$tmp/broken"
    check 1 "$tmp/broken"
done
sed '2s/bl_identity/λ/' "$good" > "$tmp/name"
prefix=$(head -n 2 "$tmp/name")
prefix=${prefix%%λ*}
{ printf '%*s' "$((block - 1 - ${#prefix}))" ''; cat "$tmp/name"; } > "$tmp/utf"
test "$(tail -c +$block "$tmp/utf" | head -c 2)" = λ
check 0 "$tmp/utf"
{ printf '%*s' "$((block - n))" ''; head -c "$((n - 1))" "$good"; printf '\r\n'; } > "$tmp/eol"
check 0 "$tmp/eol"
head -c "$((block - 1))" "$tmp/eol" > "$tmp/no-lf"
check 0 "$tmp/no-lf"
sed 's/"type":4,"value":6/"type":4,"value":5/' "$tmp/no-lf" > "$tmp/wrong"
check 1 "$tmp/wrong"
printf '%s\n' '{"inputs":10,"modes":2,"feeds":2,"runs":40}'
