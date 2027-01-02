import Std

namespace Congruence

universe u v
variable {α : Sort u} {β : α → Sort v}

theorem dependent (f : (x : α) → β x → Bool)
    {x y : α} {d : β x} {e : β y} (arg : x = y) (inst : HEq d e) :
    f x d = f y e := by
  cases arg
  cases eq_of_heq inst
  rfl

structure Entry (β : α → Sort v) where
  first : α
  second : β first
  value : Bool

def useEntry (row : Entry β) (head first second : Bool) : Option Bool :=
  if head && first && second then some row.value else none

theorem reuse (f g : (x : α) → β x → Bool)
    (row : Entry β) (x : α) (d : β x)
    (learned : row.value = f row.first row.second)
    {head first second : Bool} {v : Bool}
    (heads : head → f = g)
    (types : first → row.first = x)
    (terms : second → HEq row.second d)
    (h : useEntry row head first second = some v) :
    v = g x d := by
  simp [useEntry] at h
  obtain ⟨⟨⟨a,b⟩,c⟩,rfl⟩ := h
  rw [learned, heads a]
  exact dependent g (types b) (terms c)

theorem miss (row : Entry β) (h a b : Bool)
    (bad : h = false ∨ a = false ∨ b = false) :
    useEntry row h a b = none := by
  rcases bad with x | x | x <;> simp [useEntry, x]

theorem bothNeeded :
    ∃ (f : Prop → Bool → Bool) (p : Prop), f p true ≠ f p false :=
  ⟨fun _ b => b, ∀ n : Nat, n = n, by decide⟩

def allowance (left : Nat) := min (left / 2) 256

theorem budget (left : Nat) :
    allowance left ≤ 256 ∧ 2 * allowance left ≤ left := by
  unfold allowance
  omega

theorem refund (left unused : Nat) (h : unused ≤ allowance left) :
    left - (allowance left - unused) + (allowance left - unused) = left ∧
    left - (allowance left - unused) ≥ left / 2 := by
  have := budget left
  omega

theorem attemptLimit {a b : Nat} (ha : a ≤ 256) (hb : b ≤ 256) : a + b ≤ 512 := by
  omega

end Congruence
