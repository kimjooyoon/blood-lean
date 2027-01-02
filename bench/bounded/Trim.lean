import Std

namespace Trim

def excess (price : Int) (xs : List Int) :=
  (xs.map (fun x => max 0 (x - price))).sum

theorem cap {xs ys : List Int} (price : Int) (someRows : ys.Sublist xs) :
    ys.sum ≤ excess price xs + (ys.length : Int) * price := by
  induction someRows with
  | slnil => simp [excess]
  | @cons _ _ x _ ih =>
    unfold excess at *
    simp only [List.map_cons, List.sum_cons]
    omega
  | @cons_cons _ _ x _ ih =>
    unfold excess at *
    simp only [List.map_cons, List.sum_cons, List.length_cons, Int.natCast_add, Int.natCast_one,
      Int.add_mul, Int.one_mul]
    omega

theorem minimum {xs witness : List Int} {price : Int}
    (valid : 0 ≤ price) (chosen : witness.Sublist xs) (enough : xs.sum ≤ witness.sum)
    (tight : excess price xs + ((witness.length : Int) - 1) * price < xs.sum) :
    (∃ ys : List Int, ys.Sublist xs ∧ xs.sum ≤ ys.sum ∧ ys.length = witness.length) ∧
    (∀ ys : List Int, ys.Sublist xs → xs.sum ≤ ys.sum → witness.length ≤ ys.length) := by
  refine ⟨⟨witness, chosen, enough, rfl⟩, ?_⟩
  intro ys sub removes
  apply Nat.le_of_not_lt
  intro lt
  have size : (ys.length : Int) ≤ (witness.length : Int) - 1 := by omega
  have scaled := Int.mul_le_mul_of_nonneg_right size valid
  have bound := cap price sub
  omega

end Trim
