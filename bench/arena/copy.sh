#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
root=$PWD
tmp=$(mktemp -d .build/copy-audit.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
if test "${1:-}" = build; then
    cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
    cp bench/arena/copy_audit.blood "$tmp/src/"
    (
        cd "$tmp"
        for build in packed upstream; do
            if test "$build" = upstream; then
                awk '/^--- a\// { use=($2=="a/src/parser.blood") } use' "$root/scripts/arm64.patch" >parser.patch
                git -C "$root" apply --no-index --reverse --unidiff-zero --directory="$tmp/vendor/leaner" "$tmp/parser.patch"
                printf '%s  %s\n' d06cf46bf7493fe1b4a03a70ad0574fef5b60b4e6016e54cf3d2f903940b886a vendor/leaner/src/parser.blood | shasum -a 256 -c -s
            fi
            "$root/.tools/blood/blood" build blood_lean.copy_audit.main --release --opt 1 --offline -o "$build"
        done
        shasum -a 256 packed upstream >sha256
    ) >&2
    mkdir -p .build/copy-check
    mv "$tmp/packed" "$tmp/upstream" "$tmp/sha256" .build/copy-check/
    exit 0
fi
(cd .build/copy-check && shasum -a 256 -c -s sha256)
file=${FILE:-.build/golden/kernel.ndjson}
test -s "$file"
for build in upstream packed; do
    .build/copy-check/"$build" "$file" "$tmp/$build.d" >"$tmp/$build.count"
    read -r count digest bytes < "$tmp/$build.count"
    test "$(wc -c < "$tmp/$build.d")" -eq "$((count * 4))"
    if test "$build" = upstream; then
        original=$digest
        expressions=$count
        width=$bytes
    fi
done
test "$original" = "$digest"
test "$count" -eq "$expressions"
cmp "$tmp/upstream.d" "$tmp/packed.d"
printf '{"stream":true,"expressions":%s,"slot_bytes":[%s,%s],"mismatches":0}\n' "$count" "$width" "$bytes"
