import Std

namespace Separation

inductive Head where
  | projection
  | recursor
  deriving DecidableEq

inductive Normal where
  | numeral (n : Nat)
  | stuck (h : Head)
  | fields (ctor : Nat) (field : Nat → Normal)
  | other

inductive View where
  | unknown
  | numeral (n : Nat)
  | stuck (h : Head)
  | field (ctor index : Nat) (child : View)

inductive Observes : View → Normal → Prop where
  | unknown : Observes .unknown z
  | numeral : Observes (.numeral n) (.numeral n)
  | stuck : Observes (.stuck h) (.stuck h)
  | field : Observes child (f i) → Observes (.field c i child) (.fields c f)

def apart : Nat → View → View → Bool
  | 0, _, _ => false
  | _ + 1, .numeral m, .numeral n => decide (m ≠ n)
  | _ + 1, .stuck p, .stuck q => decide (p ≠ q)
  | k + 1, .field c i x, .field d j y =>
    decide (c = d ∧ i = j) && apart k x y
  | _ + 1, _, _ => false

theorem consistent {x y : View} {z : Normal} (hx : Observes x z) (hy : Observes y z)
    (fuel : Nat) : apart fuel x y = false := by
  induction fuel generalizing x y z with
  | zero => rfl
  | succ k ih =>
    cases hx <;> cases hy <;> simp [apart]
    intro h
    cases h
    apply ih <;> assumption

theorem separation {x y : View} {fuel : Nat} (h : apart fuel x y = true) :
    ¬ ∃ z, Observes x z ∧ Observes y z := by
  rintro ⟨z, hx, hy⟩
  rw [consistent hx hy] at h
  contradiction

theorem erased (fuel : Nat) (v : View) :
    apart fuel .unknown v = false ∧ apart fuel v .unknown = false := by
  cases fuel <;> cases v <;> simp [apart]

theorem stuckCanAgree (b : Bool) :
    Bool.rec (motive := fun _ => Bool) false true b = b := by
  cases b <;> rfl

end Separation
