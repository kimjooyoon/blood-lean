#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-scatter}
case "$profile" in
    scatter)
        module=Slot
        ns=Scatter
        roots=(Scatter.factor Scatter.packed Scatter.recover Scatter.placement Scatter.separates Scatter.samePrefix Scatter.collision Scatter.reindex Scatter.hit)
        other=Scatter.slot ;;
    span)
        module=Span
        ns=Span
        roots=(Span.earliest Span.noEarlier Span.lookup Span.offset Span.sentinel Span.space)
        other=Span.recover ;;
    horner)
        module=Horner
        ns=Horner
        roots=(Horner.action Horner.evaluate Horner.fused Horner.shared Horner.offset Horner.placement Horner.separates Horner.priorBucket)
        other=Horner.step ;;
    *) exit 2 ;;
esac
p=bench/$profile
out=.build/$profile
dir=$(mktemp -d "$out/proof.XXXXXXXX")
trap 'rm -r "$dir"' EXIT
cp "$p/$module.lean" "$dir/"
for x in "${roots[@]}"; do echo "#print axioms $x" >> "$dir/$module.lean"; done
lean -R "$dir" -DwarningAsError=true -o "$dir/$module.olean" "$dir/$module.lean" > "$dir/axioms"
awk -F"'" -v ns="$ns" '
    index($2, ns ".")!=1 || !/^\047[A-Za-z]+\.[A-Za-z]+\047 depends on axioms: \[propext(, Classical.choice)?(, Quot.sound)?\]$/ {exit 1}
    { print $2 }
' "$dir/axioms" > "$dir/names"
printf '%s\n' "${roots[@]}" | cmp - "$dir/names"
LEAN_PATH="$PWD/$dir" .lake/build/bin/blood-lean-export "$module" "${roots[@]}" > "$dir/packet"
.lake/build/bin/kernel-ref --witnesses "$dir/packet" "${roots[@]}" > "$dir/ref"
"$out/negatives" "$dir/packet" "${roots[@]}" > "$dir/reject"
for args in "$ns.missing" "${roots[0]} ${roots[0]}" "$other"; do
    if "$out/negatives" "$dir/packet" $args > "$dir/stdout" 2> "$dir/stderr"; then exit 1; fi
    test ! -s "$dir/stdout"
    grep -qx scope "$dir/stderr"
done
for workers in 1 8; do
    "$out/lab-trial" profile "$dir/packet" 1 "$workers" "${roots[@]}" > "$dir/$workers"
done
"$out/arena" "$dir/packet"
"$out/arena" --serial "$dir/packet"
jq -sce --arg profile "$profile" --rawfile names "$dir/names" --arg sha256 "$(shasum -a 256 "$dir/packet" | cut -d' ' -f1)" '
    . as [$ref,$negative,$a,$b] | ($names|split("\n")[:-1]) as $roots |
    if $ref.mutants!=($roots|length) or $negative.rejected!=$ref.mutants or
       $a.workers!=1 or $b.workers!=8 or $a.fallback!=0 or
       $a.interface_decls<=0 or $a.interface_decls!=$b.interface_decls or
       $a.checked!=$b.checked or $a.checked!=$ref.checked or $a.exprs!=$b.exprs
    then error("proof_scope") else
    {sha256:$sha256,roots:$roots,allowed:["propext","Classical.choice","Quot.sound"],
     declarations:$ref.checked,theorems:$ref.theorems,expressions:$a.exprs,interfaces:$a.interface_decls,
     workers:[$a.workers,$b.workers],mutant:"body=type",rejected:{"kernel-ref":$ref.mutants,($profile):$negative.rejected},
     mode:"per declaration",timing:false} end' "$dir"/{ref,reject,1,8}
