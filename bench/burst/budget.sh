#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/burst/budget.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
cp bench/burst/Budget.lean "$tmp/Bounds.lean"
jq -res '
    def nat: if type=="number" and .>0 and .<1000000000000000 and .==floor
        then tostring else error("budget_nat") end;
    . as [$paired,$target] |
    ["instructions","wall_ns"][] as $key |
    $target[$key] as $t | ($t.selected|length|nat) as $n |
    ($paired.cases|map(if $key=="instructions" then .after else .new_ns end)|sort|reverse|map(nat)|join(",")) as $xs |
    ($t.best|nat) as $best | ($t.fixed|nat) as $fixed | ($t.selected_max|nat) as $cap |
    "
namespace Burst.Budget.\($key)

def costs : List Nat := [\($xs)]

theorem minimum {ys : List Nat} {after : Nat}
    (selected : ys.Sublist costs) (untouched : costs.sum ≤ after + ys.sum)
    (win : after < \($best)) : \($n) ≤ ys.length := by
  have low := necessary (xs := costs) (best := \($best)) (k := \($n) - 1)
    (by unfold Desc costs; decide) selected untouched (by decide) win
  omega

theorem remaining : (costs.drop \($n)).sum = \($fixed) := by decide

theorem limit (improved : Nat) :
    (costs.drop \($n)).sum + improved < \($best) ↔ improved ≤ \($cap) := by
  rw [remaining, budget _ _ _ (by decide)]

end Burst.Budget.\($key)"' bench/burst/linux.json bench/burst/target.json >> "$tmp/Bounds.lean"
lean -DwarningAsError=true "$tmp/Bounds.lean"
