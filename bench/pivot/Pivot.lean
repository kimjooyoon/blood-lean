import Std

namespace Pivot

universe u v w z

variable {A : Type u} {B : Type v} {C : Nat → Type w} {D : Type z}

def arm (k : ((n : Nat) → C n) × D) (_ : A) (_ : B) (i : Nat) := k.1 i

def choose (fallback : (n : Nat) → C n) (k : ((n : Nat) → C n) × D)
    (value : Option (A × B)) (i : Nat) : C i.pred :=
  match value, i with
  | some (x, y), n + 1 => arm k x y n
  | none, n + 1 => fallback n
  | _, 0 => fallback 0

def probe (k : ((n : Nat) → C n) × D) (value : Option (A × B)) (i : Nat) :
    Option (C i.pred) :=
  if value.isSome && i != 0 then some (k.1 i.pred) else none

theorem sound (fallback : (n : Nat) → C n) (k : ((n : Nat) → C n) × D)
    (v : Option (A × B)) (i : Nat) (x : C i.pred)
    (ok : probe k v i = some x) : x = choose fallback k v i := by
  cases v <;> cases i <;> simp [probe, choose, arm] at *
  exact ok.symm

theorem complete (k : ((n : Nat) → C n) × D) (v : Option (A × B)) (i : Nat) :
    (probe k v i).isSome = (v.isSome && i != 0) := by
  cases v <;> cases i <;> rfl

def lane (x : Nat → UInt8) (i : Nat) : UInt8 :=
  if i < 16 then x i else 0

set_option maxRecDepth 4096 in
set_option maxHeartbeats 400000 in
private theorem permutation : ∀ p : Fin 256,
    (p.val < 16 → 16 ≤ (p.val ^^^ 16)) ∧
    (16 ≤ p.val → p.val < 32 → (p.val ^^^ 16) = p.val - 16) ∧
    (32 ≤ p.val → 16 ≤ (p.val ^^^ 16)) := by decide

theorem merge (lo hi : Nat → UInt8) (p : Fin 256) :
    (lane lo p.val ||| lane hi (p.val ^^^ 16)) =
      if p.val < 16 then lo p.val else if p.val < 32 then hi (p.val - 16) else 0 := by
  obtain ⟨a, b, c⟩ := permutation p
  by_cases h : p.val < 16
  · simp [lane, h, Nat.not_lt.mpr (a h)]
  by_cases t : p.val < 32
  · have u : p.val - 16 < 16 := by omega
    simp [lane, h, t, b (Nat.le_of_not_lt h) t, u]
  simp [lane, h, t, Nat.not_lt.mpr (c (Nat.le_of_not_lt t))]

end Pivot
