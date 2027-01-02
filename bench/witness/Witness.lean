import Std

namespace Witness

universe u v w

structure Cell (P : Nat → Prop) where
  value : Nat
  valid : P value

variable {P : Nat → Prop} {A : Type u} {B : Type v} {C : Type w}

theorem cell {x y : Cell P} (h : x.value = y.value) : x = y := by
  cases x
  cases y
  cases h
  rfl

def replay (saved : Bool) (current : Bool × B) (yes no : B → C) : C :=
  if saved then yes current.2 else no current.2

theorem branch (f : A → Cell P → Cell P → Bool × B) {p q : A}
    {x y x' y' : Cell P} (same : p = q)
    (left : x.value = x'.value) (right : y.value = y'.value)
    (yes no : B → C) :
    replay (f p x y).1 (f q x' y') yes no =
      replay (f q x' y').1 (f q x' y') yes no := by
  rw [same, cell left, cell right]

theorem keep (b : Bool) (x y : B) (yes no : B → C) :
    replay (b, x).1 (b, y) yes no = if b then yes y else no y := rfl

theorem key (x y z w : UInt32) :
    ((x.toUInt64 <<< 32) ||| y.toUInt64) = ((z.toUInt64 <<< 32) ||| w.toUInt64) ↔
      x = z ∧ y = w := by
  bv_decide

end Witness
