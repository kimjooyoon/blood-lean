#!/bin/sh
set -eu
set -o pipefail
cd "$(dirname "$0")/../.."
tmp=$1
case "$tmp" in .build/flow/check.????????) ;; *) exit 2 ;; esac
root=$PWD
exe=$root/.build/flow/arena
gold=.build/golden/kernel.ndjson
mkdir "$tmp/.build"
for f in src scripts tests bench Makefile *.lean lean-toolchain package.blood package.lock workspace.blood lakefile.toml lake-manifest.json; do
    ln -s "$root/$f" "$tmp/$f"
done
ln -s "$root/.build/arena-2027-01-01" "$tmp/.build/arena-2027-01-01"
ln -s "$exe" "$tmp/.build/blood-lean-arena"
(cd "$tmp" && "$root/.build/blood-lean-lab" arena-local) > "$tmp/verified"
cmp "$tmp/verified" bench/arena.json
expect_code() {
    want=$1
    shift
    rc=0
    "$exe" "$@" < "$gold" > "$tmp/out" || rc=$?
    test "$rc" = "$want" && test ! -s "$tmp/out"
}
for bytes in 0 6681565 6681567 17179869185 bad; do expect_code 2 --stream "$bytes" auto; done
expect_code 2 --stream 6681566 0
expect_code 2 --file "$gold" 3
expect_code 2 --bad 6681566 1
expect_code 0 "$gold"
for width in auto 1 2 4 8; do
    "$exe" --file "$gold" "$width" > "$tmp/file"
    cat "$gold" | "$exe" --stream 6681566 "$width" > "$tmp/pipe"
    jq -se '.[1].bytes==6681566 and .[1].checked==2330 and .[1].theorems==979 and
        (map(del(.bytes,.load_ns,.verify_ns))|.[0]==.[1])' "$tmp/file" "$tmp/pipe" >/dev/null
done
sha=3c0b7ad7a3ebe7a143b10a850db4e56db1c6d97af00f94a8b2c94e2ecd251066
delta=bench/arena/replay-merged.json
printf '%s  %s\n' "$sha" "$delta" | shasum -a 256 -c -s
rev=$(jq -er '.revision' "$delta")
for key in bad-prelude/forged-list-utf8encode-false bugs/let-slot-retry; do
    for ext in yaml ndjson; do
        curl -qfsSL --retry 2 --max-time 30 --max-filesize 131072 \
            "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$rev/tests/$key.$ext" -o "$tmp/test.$ext"
        digest=$(jq -er --arg k "$key" --arg ext "$ext" '.added[] | select(.file==$k and .expected=="reject")
            | if $ext=="yaml" then .label_sha256 else .sha256 end' "$delta")
        printf '%s  %s\n' "$digest" "$tmp/test.$ext" | shasum -a 256 -c -s
    done
    expect_code 1 "$tmp/test.ndjson"
    bytes=$(stat -f %z "$tmp/test.ndjson")
    rc=0
    "$exe" --stream "$bytes" auto < "$tmp/test.ndjson" > "$tmp/out" || rc=$?
    test "$rc" = 1
    test ! -s "$tmp/out"
done
printf '495\n'
