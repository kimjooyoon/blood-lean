#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
root=$PWD
stage=$(mktemp -d .build/arena-replay.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
head=8d0b497a98d91b40ba71fb0e98c228df25f7feee
curl -qfsSL --retry 3 --max-time 25 --max-filesize 65536 \
    "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$head/checkers/blood-lean.yaml" -o "$stage/entry.yaml"
printf '%s  %s\n' 4fffdc0dddbdcabb66a0f33081f451429d362db44b57e42c4f3099354292e706 "$stage/entry.yaml" | shasum -a 256 -c -s
if test "$2" = replay-merged || test "$2" = replay-pgo || test "$2" = replay-packed || test "$2" = replay-width; then
    a=af4cbec9706232708f9f113970d0c1cf4160cef3
    b=c6685e8bb0e1c6d368d36708b14fcda440ec6b01
    curl -qfsSL --retry 2 --max-time 35 --max-filesize 4194304 \
        "https://api.github.com/repos/leanprover/lean-kernel-arena/compare/$a...$b" -o "$stage/changes"
    jq -er --arg a "$a" --arg b "$b" \
        'select(.status=="ahead" and .base_commit.sha==$a and .merge_base_commit.sha==$a and .commits[-1].sha==$b and (.files|length)<300)
         | .files[] | select((.filename|startswith("tests/")) or ((.previous_filename // "")|startswith("tests/"))) | [.status,.filename]|@tsv' \
        "$stage/changes" >"$stage/unsorted"
    LC_ALL=C sort "$stage/unsorted" >"$stage/diff"
    mkdir -p "$stage/bad-prelude" "$stage/bugs"
    for key in bad-prelude/forged-list-utf8encode-false bugs/let-slot-retry; do
        for ext in yaml ndjson; do
            curl -qfsSL --retry 2 --max-time 30 --max-filesize 131072 \
                "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$b/tests/$key.$ext" -o "$stage/$key.$ext"
        done
        grep -Fxq "file: tests/$key.ndjson" "$stage/$key.yaml"
        grep -Fxq "outcome: reject" "$stage/$key.yaml"
    done
fi
rev=$(sed -n 's/^rev: //p' "$stage/entry.yaml")
base=.
if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
    base=$stage/history
    git init -q "$base"
    git -C "$base" fetch -q --depth 1 https://github.com/kimjooyoon/blood-lean.git "$rev"
    test "$(git -C "$base" rev-parse FETCH_HEAD)" = "$rev"
fi
mkdir -p "$stage/pr/.tools"
git -C "$base" archive "$rev" src scripts bench/arena/build.sh Makefile package.blood package.lock workspace.blood >"$stage/source.tar"
tar -xf "$stage/source.tar" -C "$stage/pr"
ln -s "$root/.tools/blood" "$stage/pr/.tools/blood"
(cd "$stage/pr" && sh bench/arena/build.sh) >&2
"$1" --replay "$stage" "$2" "$head"
