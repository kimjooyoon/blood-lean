import Std

namespace Bounded

def grant (steps : Nat) := min 64 (steps / 2)
def restore (steps left : Nat) := steps - (grant steps - left)

theorem reserve (steps left : Nat) (valid : left ≤ grant steps) :
    let next := restore steps left
    grant steps ≤ 64 ∧ (steps + 1) / 2 ≤ next ∧ next ≤ steps ∧
    next + (grant steps - left) = steps := by
  simp only [restore, grant] at *
  omega

theorem nested (steps inner left : Nat)
    (start : inner ≤ grant steps) (done : left ≤ inner) :
    restore steps left + (inner - left) + (grant steps - inner) = steps := by
  simp only [restore]
  have h := (reserve steps left (Nat.le_trans done start)).2.2.2
  unfold restore at h
  omega

inductive Answer where
  | equal
  | different
  | stopped

def decideBy (probe : Answer) (unfold : Unit → Bool) : Bool :=
  match probe with
  | .equal => true
  | .different | .stopped => unfold ()

theorem conservative (equal : Prop) (probe : Answer) (unfold : Unit → Bool)
    (congruent : probe = .equal → equal)
    (reduce : probe ≠ .equal → (unfold () = true ↔ equal)) :
    decideBy probe unfold = true ↔ equal := by
  cases probe with
  | equal => exact ⟨fun _ => congruent rfl, fun _ => rfl⟩
  | different | stopped => exact reduce (by intro h; cases h)

example : decideBy .different (fun _ => true) = true := rfl
example : decideBy .stopped (fun _ => false) = false := rfl

end Bounded
