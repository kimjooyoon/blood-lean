import Std

namespace Frontier

variable {n cut : Nat} {passed : Nat → Prop}

inductive Visit (passed : Nat → Prop) (cut i : Nat) : Prop where
  | success (ok : passed i)
  | failure (recorded : cut ≤ i)
  | skipped (seen : Nat) (monotone : cut ≤ seen) (pruned : seen ≤ i)

def Complete (n : Nat) (passed : Nat → Prop) := ∀ i < n, passed i

theorem checkedPrefix (joined : ∀ i < n, Visit passed cut i) (bound : cut ≤ n) :
    Complete cut passed := by
  intro i hi
  cases joined i (by omega) with
  | success ok => exact ok
  | failure _ | skipped _ _ _ => omega

theorem resume (joined : ∀ i < n, Visit passed cut i) (bound : cut ≤ n) :
    Complete n passed ↔ ∀ i, cut ≤ i → i < n → passed i := by
  constructor
  · exact fun all i _ hi => all i hi
  · intro suffix i hi
    by_cases h : i < cut
    · exact checkedPrefix joined bound i h
    · exact suffix i (Nat.le_of_not_lt h) hi

theorem firstError (joined : ∀ i < n, Visit passed cut i) (bound : cut ≤ n)
    {i : Nat} (bad : ¬passed i) : cut ≤ i := by
  exact Nat.le_of_not_lt fun hi => bad (checkedPrefix joined bound i hi)

theorem merge (a b c : Nat) : min (min c a) b = min (min c b) a := by omega

theorem earlierBlocks {valid : Nat → Prop} (prior : ∀ i < cut, valid i)
    (later : ∀ i, cut ≤ i → i < n → valid i) : Complete n valid := by
  intro i hi
  by_cases h : i < cut
  · exact prior i h
  · exact later i (Nat.le_of_not_lt h) hi

theorem partition (bound : cut ≤ n) : cut + (n - cut) = n := by omega

end Frontier
