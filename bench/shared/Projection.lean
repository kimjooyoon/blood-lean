import Std

namespace Projection

inductive Term where
  | var (index : Nat)
  | const (name : Nat) (param : Bool)
  | app (fn arg : Term)
  | bind (domain body : Term)

def reads : Term → Nat → Prop
  | .var j, i => i = j
  | .const _ _, _ => False
  | .app f x, i => reads f i ∨ reads x i
  | .bind d b, i => reads d i ∨ reads b (i+1)

def levels : Term → Bool
  | .var _ => false
  | .const _ p => p
  | .app f x | .bind f x => levels f || levels x

abbrev Frame := Nat → Nat

def push (v : Nat) (ρ : Frame) : Frame
  | 0 => v
  | i+1 => ρ i

structure Algebra where
  atom : Nat → Nat → Nat
  apply : Nat → Nat → Nat
  binder : Nat → (Nat → Nat) → Nat

def eval (a : Algebra) (u : Nat) (ρ : Frame) : Term → Nat
  | .var i => ρ i
  | .const n p => a.atom n (if p then u else 0)
  | .app f x => a.apply (eval a u ρ f) (eval a u ρ x)
  | .bind d b => a.binder (eval a u ρ d) (fun v => eval a u (push v ρ) b)

theorem projected (a : Algebra) (t : Term) {u v : Nat} {ρ σ : Frame}
    (lv : levels t = true → u = v) (fv : ∀ i, reads t i → ρ i = σ i) :
    eval a u ρ t = eval a v σ t := by
  induction t generalizing ρ σ with
  | var i => exact fv i rfl
  | const n p =>
    cases p
    · rfl
    · rw [lv rfl]
      rfl
  | app f x ihf ihx =>
    have l := ihf (fun h => lv (by simp [levels, h])) (fun i h => fv i (.inl h))
    have r := ihx (fun h => lv (by simp [levels, h])) (fun i h => fv i (.inr h))
    simp only [eval, l, r]
  | bind d b ihd ihb =>
    have dom := ihd (fun h => lv (by simp [levels, h])) (fun i h => fv i (.inl h))
    simp only [eval, dom]
    apply congrArg
    funext y
    apply ihb (fun h => lv (by simp [levels, h]))
    intro i h
    cases i with
    | zero => rfl
    | succ i => exact fv i (.inr h)

def hits {α β : Type} [DecidableEq β] (key : α → β) : List α → Nat
  | [] => 0
  | x :: xs => hits key xs + if key x ∈ xs.map key then 1 else 0

theorem refinement {α β γ : Type} [DecidableEq β] [DecidableEq γ]
    (fine : α → β) (forget : β → γ) (xs : List α) :
    hits fine xs ≤ hits (forget ∘ fine) xs := by
  induction xs with
  | nil => exact Nat.le_refl _
  | cons x xs ih =>
    simp only [hits]
    apply Nat.add_le_add ih
    split
    · next h =>
      have mapped := List.mem_map_of_mem (f := forget) h
      rw [List.map_map] at mapped
      simp [Function.comp_apply, mapped]
    · exact Nat.zero_le _

example : hits Prod.fst [(7,3),(7,4)] = 1 ∧ hits id [(7,3),(7,4)] = 0 := by decide

end Projection
