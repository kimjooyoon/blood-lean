import Std

namespace Focus

def excess (xs : List Nat) (p : Nat) := (xs.map (fun x => x - p)).sum

theorem upper {xs ys : List Nat} (sub : ys.Sublist xs) (p : Nat) :
    ys.sum ≤ ys.length * p + excess xs p := by
  induction sub with
  | slnil => simp [excess]
  | cons x _ ih =>
    simp only [excess, List.map_cons, List.sum_cons] at *
    omega
  | cons_cons x _ ih =>
    simp only [excess, List.map_cons, List.sum_cons, List.length_cons, Nat.add_mul, Nat.one_mul] at *
    omega

theorem minimum {xs chosen : List Nat} (goal p : Nat)
    (subset : chosen.Sublist xs) (covered : goal ≤ chosen.sum)
    (certificate : chosen.length = 0 ∨ (chosen.length - 1) * p + excess xs p < goal) :
    (chosen.Sublist xs ∧ goal ≤ chosen.sum) ∧
    ∀ other : List Nat, other.Sublist xs → goal ≤ other.sum → chosen.length ≤ other.length := by
  refine ⟨⟨subset, covered⟩, ?_⟩
  intro other shares enough
  by_cases h : chosen.length ≤ other.length
  · exact h
  have size : other.length ≤ chosen.length - 1 := by omega
  have smaller := Nat.mul_le_mul_right p size
  have lim := upper shares p
  omega

theorem mustChange {xs chosen other : List Nat} (peer p after : Nat)
    (subset : chosen.Sublist xs)
    (covered : xs.sum + 1 - peer ≤ chosen.sum)
    (certificate : chosen.length = 0 ∨ (chosen.length - 1) * p + excess xs p < xs.sum + 1 - peer)
    (affected : other.Sublist xs)
    (wins : xs.sum - other.sum + after < peer) :
    chosen.length ≤ other.length ∧ after + xs.sum < peer + other.sum := by
  have need : xs.sum + 1 - peer ≤ other.sum := by omega
  exact ⟨(minimum _ p subset covered certificate).2 other affected need, by omega⟩

end Focus
