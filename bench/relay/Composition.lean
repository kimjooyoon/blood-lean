import Std

namespace Relay

universe u v w

variable {A : Type u} {B : A → Type v} {C : A → Sort w}

abbrev Step (A : Type u) (B : A → Type v) := (x : A) → B x → B x

def nested (k : (x : A) → B x → C x) : List (Step A B) → (x : A) → B x → C x
  | [] => k
  | g :: gs => fun x y => nested k gs x (g x y)

def loop (gs : List (Step A B)) (x : A) (y : B x) : B x :=
  gs.foldl (fun b g => g x b) y

theorem collapse (k : (x : A) → B x → C x) (gs : List (Step A B)) (x : A) (y : B x) :
    nested k gs x y = k x (loop gs x y) := by
  induction gs generalizing y with
  | nil => rfl
  | cons g gs ih => exact ih (g x y)

theorem resume (k : (x : A) → B x → C x) (gs : List (Step A B)) (x : A) (y : B x) (n : Nat) :
    nested k gs x y = nested k (gs.drop n) x (loop (gs.take n) x y) := by
  rw [collapse, collapse]
  unfold loop
  rw [← List.foldl_append, List.take_append_drop]

theorem ignore (k : (x : A) → C x) (gs : List (Step A B)) (x : A) (y : B x) :
    nested (fun a _ => k a) gs x y = k x := by
  rw [collapse]

theorem project {F : Type w} (p : ((a : A) → B a → F) × Nat)
    (gs : List (Step A B)) (x : A) (y : B x) :
    nested (C := fun _ => F) (fun a b => p.1 a b) gs x y = p.1 x (loop gs x y) := by
  rw [collapse]

end Relay
