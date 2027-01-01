import Init

namespace Stride

def size (total width workers : Nat) : Nat :=
  max (max 1 (min (total / (workers * 256)) 8192)) (min (width / 32) 32)

theorem bounds (total width workers : Nat) :
    0 < size total width workers ∧ size total width workers ≤ 8192 := by
  unfold size
  omega

def claimed (start stop step ticket index : Nat) : Prop :=
  start + ticket * step ≤ index ∧ index < min stop (start + ticket * step + step)

theorem ticket_iff {start stop step ticket index : Nat} (pos : 0 < step) :
    claimed start stop step ticket index ↔
    start ≤ index ∧ index < stop ∧ (index - start) / step = ticket := by
  unfold claimed
  constructor
  · rintro ⟨lo, hi⟩
    refine ⟨by omega, by omega, Nat.div_eq_of_lt_le (by omega) ?_⟩
    rw [Nat.succ_mul]
    omega
  · rintro ⟨lo, hi, rfl⟩
    have lower := Nat.div_mul_le_self (index - start) step
    have upper := (Nat.div_lt_iff_lt_mul pos).mp (Nat.lt_succ_self ((index - start) / step))
    rw [Nat.succ_mul] at upper
    omega

theorem partition (total workers start stop index : Nat) (lo : start ≤ index) (hi : index < stop) :
    ∃ ticket, claimed start stop (size total (stop - start) workers) ticket index ∧
    ∀ other, claimed start stop (size total (stop - start) workers) other index → other = ticket := by
  let step := size total (stop - start) workers
  have pos : 0 < step := (bounds _ _ _).1
  refine ⟨(index - start) / step, (ticket_iff pos).mpr ⟨lo, hi, rfl⟩, ?_⟩
  intro ticket h
  exact ((ticket_iff pos).mp h).2.2.symm

theorem no_wrap {cursor total workers width exits : Nat}
    (limit : cursor < 2 ^ 32) (lanes : workers ≤ 16) (last : exits ≤ workers + 1) :
    cursor + exits * size total width workers < 2 ^ 64 := by
  have step := (bounds total width workers).2
  have lim := Nat.mul_le_mul last step
  have count := Nat.mul_le_mul_right 8192 (Nat.succ_le_succ lanes)
  omega

end Stride
