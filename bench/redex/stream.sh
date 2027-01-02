#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-redex}
case "$profile" in redex|fold|pipe|burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|reserve|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
tmp=$(mktemp -d "$out/stream.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
tool=$out/arena
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
test -x "$tool"
test "$(sha bench/standings.json)" = c71af3ea536d87e0d23f021cf4c80982c7a981062028bb5c0c61724c6b2e7e39
before=$(sha "$tool")
cat_input() {
    case "$1" in
        init|std|perf/grind-ring-5|perf/unit-like-eta-fail)
            local f=.build/arena-extended/good/$1.ndjson
            if test -f "$f.gz"; then gzip -dc "$f.gz"; else cat "$f"; fi ;;
        reachability) cat .build/arena-reach/good/reachability.ndjson ;;
        cedar|con-leche) gzip -dc ".build/arena-library/good/$1.ndjson.gz" ;;
        mathlib|cslib|navier-stokes-euler) zstd -qdc ".build/arena-library/good/$1.ndjson.zst" ;;
        *) return 2 ;;
    esac
}
mkfifo "$tmp/feed"
jq -er '.missing[]|[.name,.sha256,.size]|@tsv' bench/standings.json > "$tmp/list"
while read -r name expected bytes; do
    "$tool" "$tmp/feed" < /dev/null &
    checker=$!
    rc=0
    cat_input "$name" | tee "$tmp/feed" | shasum -a 256 > "$tmp/digest" || rc=$?
    wait "$checker"
    test "$rc" = 0
    test "$(cut -d' ' -f1 < "$tmp/digest")" = "$expected"
    jq -nc --arg name "$name" --arg hash "$expected" --argjson bytes "$bytes" \
       '{name:$name,sha256:$hash,bytes:$bytes,exit:0}' >> "$tmp/records"
done < "$tmp/list"
test "$(sha "$tool")" = "$before"
jq -sce --arg binary "$before" 'if length!=10 then error("coverage") else
    {official:false,stream:true,arena:$binary,cases:.,bytes:(map(.bytes)|add),largest:(map(.bytes)|max)} end' "$tmp/records"
