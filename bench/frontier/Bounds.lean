import Std

namespace Frontier

theorem loadSum (loads : List Nat) (span : Nat) (limit : ∀ n ∈ loads, n ≤ span) :
    loads.sum ≤ loads.length * span := by
  induction loads with
  | nil => simp
  | cons x xs ih =>
    have head := limit x (by simp)
    have tail := ih (fun y hy => limit y (by simp [hy]))
    simp only [List.length_cons, List.sum_cons, Nat.add_mul, Nat.one_mul]
    omega

theorem eightLanes (loads : List Nat) (span work indivisible : Nat)
    (workers : loads.length = 8) (total : loads.sum = work)
    (piece : ∃ n ∈ loads, indivisible ≤ n) (limit : ∀ n ∈ loads, n ≤ span) :
    max ((work + 7) / 8) indivisible ≤ span := by
  have h := loadSum loads span limit
  rw [workers, total] at h
  obtain ⟨n, member, fit⟩ := piece
  have hn := limit n member
  omega

theorem residual (elapsed compare rest : Nat) (nested : compare ≤ elapsed)
    (contains : rest + compare ≤ elapsed) : rest ≤ elapsed - compare := by omega

end Frontier
