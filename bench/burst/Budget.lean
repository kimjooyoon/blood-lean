import Std

namespace Burst.Budget

def Desc (xs : List Nat) := xs.Pairwise (· ≥ ·)

theorem skip {a : Nat} {xs : List Nat} (h : Desc (a :: xs)) (n : Nat) :
    (xs.take n).sum ≤ ((a :: xs).take n).sum := by
  induction n generalizing a xs with
  | zero => simp
  | succ n ih =>
    cases xs with
    | nil => simp
    | cons b xs =>
      have hab : b ≤ a := (List.pairwise_cons.mp h).1 b (by simp)
      have le := ih (a := b) (xs := xs) (List.pairwise_cons.mp h).2
      simp only [List.take_succ_cons, List.sum_cons]
      omega

theorem maximal {xs ys : List Nat} (selected : ys.Sublist xs) (h : Desc xs) :
    ys.sum ≤ (xs.take ys.length).sum := by
  induction selected with
  | slnil => simp
  | cons a _ ih => exact Nat.le_trans (ih (List.pairwise_cons.mp h).2) (skip h _)
  | cons_cons a _ ih =>
    simp only [List.length_cons, List.take_succ_cons, List.sum_cons]
    exact Nat.add_le_add_left (ih (List.pairwise_cons.mp h).2) a

theorem necessary {xs ys : List Nat} {k best after : Nat}
    (h : Desc xs) (selected : ys.Sublist xs)
    (untouched : xs.sum ≤ after + ys.sum)
    (bound : (xs.take k).sum + best ≤ xs.sum)
    (win : after < best) : k < ys.length := by
  apply Nat.lt_of_not_ge
  intro short
  have le := maximal selected h
  have e : k = ys.length + (k - ys.length) := by omega
  rw [e, List.take_add, List.sum_append] at bound
  omega

theorem budget (fixed improved best : Nat) (room : fixed < best) :
    fixed + improved < best ↔ improved ≤ best - fixed - 1 := by
  omega

end Burst.Budget
