#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile="${1:-scratch}"
. bench/scratch/profile.sh
root=$PWD
dir=$out
tmp=$(mktemp -d "$dir/check.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
mkdir -p "$tmp/.build/binders/run.scratch"
for f in src scripts tests bench Makefile ./*.lean lean-toolchain package.blood package.lock workspace.blood lakefile.toml lake-manifest.json; do
    ln -s "$root/$f" "$tmp/"
done
ln -s "$root/.build/arena-2027-01-01" "$tmp/.build/"
ln -s "$root/$dir/arena" "$tmp/.build/blood-lean-arena"
ln -s "$root/.build/binders/oracle" "$tmp/.build/binders/"
(cd "$tmp" && "$root/$dir/binders" verify .build/binders/run.scratch) > "$tmp/binders.json"
cmp "$tmp/binders.json" bench/binders/results.json
(cd "$tmp" && "$root/.build/blood-lean-lab" arena-local) > "$tmp/arena.json"
cmp "$tmp/arena.json" bench/arena.json
rev=$(jq -er .revision bench/arena/replay-merged.json)
for key in bad-prelude/forged-list-utf8encode-false bugs/let-slot-retry; do
    name=${key##*/}
    file=.build/arena-439/$name.ndjson
    if ! test -f "$file"; then
        file="$tmp/$name.ndjson"
        curl -qfsSL --retry 2 --max-time 30 --max-filesize 131072 \
            "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$rev/tests/$key.ndjson" -o "$file"
    fi
    digest=$(jq -er --arg id "$name" '.added[] |select(.file|endswith($id))|.sha256' bench/arena/replay-merged.json)
    printf '%s  %s\n' "$digest" "$file" | shasum -a 256 -c -s
    rc=0
    "$dir/arena" "$file" || rc=$?
    test "$rc" = 1
done
printf '%s\n' '{"archive":493,"added":2,"binders":1456}'
