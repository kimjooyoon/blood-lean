import Std

namespace Peak

theorem below (xs : List Nat) (best : Nat) (pos : 0 < best) :
    xs.foldl max 0 < best ↔ ∀ x ∈ xs, x < best := by
  suffices ∀ acc : Nat, xs.foldl max acc < best ↔ acc < best ∧ ∀ x ∈ xs, x < best by
    simpa [pos] using this 0
  induction xs with
  | nil => simp
  | cons x xs ih =>
    intro a
    have bound : max a x < best ↔ a < best ∧ x < best := by omega
    simp [ih, bound, and_assoc]

theorem required {α : Type} (ids : List α) (rss next : α → Nat) (best : Nat)
    (pos : 0 < best) (wins : (ids.map next).foldl max 0 < best)
    (i : α) (member : i ∈ ids) (high : best ≤ rss i) :
    next i < rss i := by
  exact Nat.lt_of_lt_of_le ((below _ best pos).mp wins _ (List.mem_map_of_mem member)) high

theorem sufficient {α : Type} (ids : List α) (rss next : α → Nat) (best : Nat)
    (pos : 0 < best) (stable : ∀ i ∈ ids, rss i < best → next i ≤ rss i)
    (cut : ∀ i ∈ ids, best ≤ rss i → next i ≤ best - 1) :
    (ids.map next).foldl max 0 < best := by
  apply (below _ best pos).mpr
  intro v hv
  obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hv
  by_cases h : rss i < best
  · exact Nat.lt_of_le_of_lt (stable i hi h) h
  · have := cut i hi (Nat.le_of_not_lt h)
    omega

end Peak
