import Init

namespace Spines

def state (value ty : Bool) : Nat :=
  (if value then 2 else 0) + (if ty then 1 else 0)

theorem state_range (v t : Bool) : state v t < 4 := by
  cases v <;> cases t <;> decide

def slot (bucket : Nat) (v t : Bool) : Nat := bucket * 4 + state v t

theorem slot_range (b : Nat) (h : b < 7) (v t : Bool) : slot b v t < 28 := by
  have := state_range v t
  unfold slot
  omega

theorem recover (b : Nat) (v t : Bool) :
    slot b v t / 4 = b ∧ slot b v t % 4 = state v t := by
  have := state_range v t
  unfold slot
  omega

theorem unique (a b : Nat) (v t x y : Bool) :
    slot a v t = slot b x y ↔ a = b ∧ v = x ∧ t = y := by
  constructor
  · intro eq
    have h := recover a v t
    rw [eq] at h
    have k := recover b x y
    refine ⟨h.1.symm.trans k.1, ?_⟩
    have hs := h.2.symm.trans k.2
    cases v <;> cases t <;> cases x <;> cases y <;> simp_all [state]
  · rintro ⟨rfl, rfl, rfl⟩
    rfl

end Spines
