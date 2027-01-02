#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/horner
out=.build/horner
tool=.build/round/compare
mkdir -p "$out"
dir=$(mktemp -d "$out/order.XXXXXXXX")
trap 'rm -r "$dir"' EXIT
"$tool" mathlib-pool horner "$p" | cmp - "$p/balance.json"
cp "$p"/{mathlib,mathlib2,mathlib3,reverse,reverse2,reverse3}.json "$dir/"
reject() {
    if "$tool" mathlib-pool horner "$dir" > "$dir/out" 2> "$dir/err"; then exit 1; fi
    test ! -s "$dir/out"
    grep -qx "$1" "$dir/err"
}
for field in baseline candidate archive os compiler cpu; do
    jq -c --arg field "$field" '.[$field]=("0"*64)' "$p/reverse.json" > "$dir/reverse.json"
    reject pool_scope
done
cp "$p/mathlib.json" "$dir/reverse.json"
reject mathlib_scope
cp "$p/reverse2.json" "$dir/reverse.json"
reject pool_duplicate
jq -c '.after.exit[0]=1' "$p/reverse.json" > "$dir/reverse.json"
reject mathlib_sample
jq -c '.before.wall_ns[1]=0' "$p/reverse.json" > "$dir/reverse.json"
reject mathlib_counter
jq -c '.peak_footprint=[]' "$p/reverse.json" > "$dir/reverse.json"
reject mathlib_memory
