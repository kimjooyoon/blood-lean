#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
case "$1" in
    reference) profile=bounded ;;
    compact|collision) profile=span ;;
    *) exit 2 ;;
esac
. bench/scratch/profile.sh
dir=.build/span
mkdir -p "$dir"
tmp=$(mktemp -d "$dir/trace.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
apply_kernel "$tmp"
cp bench/span/copy_audit.blood "$tmp/src/"
cp bench/span/table.blood "$tmp/vendor/leaner/src/"
if [[ $1 == collision ]]; then
    src="$tmp/vendor/leaner/src/parser.blood"
    sed -i '' 's/(key + more.to_u64() \* 4) \& last }/(key + more.to_u64() * 4) \& last \& 0 }/' "$src"
    test "$(grep -Fxc 'fn copy_slot(key: u64, more: u32, last: u64) -> u64 { (key + more.to_u64() * 4) & last & 0 }' "$src")" = 1
fi
kit=$PWD/.tools/blood/blood
(cd "$tmp"; "$kit" build blood_lean.copy_audit.main --release --opt 2 --offline -o trace >&2)
mv "$tmp/trace" "$dir/$1"
