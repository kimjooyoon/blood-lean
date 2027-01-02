import Std.Tactic.BVDecide

namespace Fusion

abbrev Id := BitVec 32

def pair (ty value : Id) : BitVec 64 :=
  (value.zeroExtend 64 <<< 32) ||| ty.zeroExtend 64

theorem projections (ty value : Id) :
    ((pair ty value).truncate 32, ((pair ty value >>> 32).truncate 32)) = (ty, value) := by
  unfold pair
  simp only [Prod.mk.injEq]
  bv_decide

theorem emptyValue (ty : Id) : pair ty 0 = ty.zeroExtend 64 := by
  unfold pair
  bv_decide

theorem suffix (leading arity remaining : Nat) (hi : leading + arity < 16)
    (lo : remaining < arity) :
    (leading + arity - remaining - 1) % 16 = leading + (arity - 1 - remaining) ∧
    leading ≤ leading + arity - remaining - 1 ∧
    leading + arity - remaining - 1 < leading + arity := by
  omega

theorem lookup (n : BitVec 64) (hi : n < 16) : n &&& 15 = n := by
  bv_decide

theorem assemble (eval : α → β) (apply : β → β → β) (head : β)
    (xs ys : List α) (leading values : List β)
    (left : leading = xs.map eval) (right : values = ys.map eval) :
    values.foldl apply (leading.foldl apply head) =
    ((xs ++ ys).map eval).foldl apply head := by
  simp [left, right, List.foldl_append]

theorem mix (step : α → β → α) (seed : α) (leading values : List β) :
    (leading ++ values).reverse.foldl step seed =
    leading.reverse.foldl step (values.reverse.foldl step seed) := by
  simp [List.foldl_append]

end Fusion
