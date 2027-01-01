#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
root=$PWD
dir=$(mktemp -d .build/storage.XXXXXXXX)
trap 'rm -rf "$dir"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$dir/"
.build/blood-lean-lab storage >"$dir/healthy"
inject() {
    src=vendor/leaner/src/$1.blood
    sed "$2" "$src" >"$dir/$src"
    if cmp -s "$src" "$dir/$src"; then exit 1; fi
    (cd "$dir" && "$root/.tools/blood/blood" build blood_lean.lab.main --release --opt 1 --offline -o mutant) >&2
    if test "$3" = healthy; then
        "$dir/mutant" storage | cmp "$dir/healthy" -
        cp "$src" "$dir/$src"
        return
    fi
    rc=0
    "$dir/mutant" storage >"$dir/error" 2>&1 || rc=$?
    if test "$rc" != 1 || ! grep -Fxq "\"$3 \"" "$dir/error"; then cat "$dir/error" >&2; exit 1; fi
    cp "$src" "$dir/$src"
}
inject big_nats 's/if a\[i\] != 0 { add_row/if i + 1 < n \&\& a[i] != 0 { add_row/' SparseProduct
inject retained 's/\.Or => b.bit_or(s.x, s.y, false)/.Or => b.bit_or(s.x, s.y, true)/' LimbReplay
inject retained 's/b.recent + ACTIVE_PARTS + side/b.recent + ACTIVE_PARTS + (side \& 2)/' LimbReplay
inject hc 's/if h.bigs.is_result(i) {/if h.bigs.is_result(i) || h.bigs.len > 128 {/' LiteralEquality
collision='s/let x = hc_done(key + hc_mix8(v))/let x = if tag == V_LAM { hc_done(key) } else { hc_done(key + hc_mix8(v)) }/'
inject retained "$collision" healthy
inject retained "$collision; s/let need = (1 << n.to_u32()) - 1/let need = 0u32/" ClosureEquality
inject parser 's/if wide == 0 || same_wide_copy(xs, stored, left, right)/if wide == 0 || wide == COPY_WIDE/' CopyEquality
inject parser 's/if e.a == name \&\& e.b == field { return stored }/if e.tag == EXPR_PROJ { return stored }/' CopyEquality
inject parser 's/if (c\[COPY_ID\] \& COPY_PROJ) != 0 { c\[COPY_MORE\] } else { 0 }/0/' CopyEquality
.build/blood-lean-lab storage | cmp "$dir/healthy" -
printf '%s\n' '{"controls":8,"detected":8,"forced_collisions":true,"clean":true}'
