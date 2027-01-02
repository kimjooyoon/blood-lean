import Std

namespace Projection

variable {α : Type}

def boundary : List α → List α → Option Nat → Prop
  | xs, ys, none => xs = ys
  | xs, ys, some k => (∀ i < k, xs[i]? = ys[i]?) ∧ xs[k]? ≠ ys[k]?

def within (n : Nat) : Option Nat → Prop
  | none => True
  | some k => n ≤ k

def args (xs : List α) (n : Nat) : Fin n → Option α :=
  fun i => xs[i.val]?

theorem criterion {xs ys : List α} {k : Option Nat} (n : Nat) (h : boundary xs ys k) :
    within n k ↔ args xs n = args ys n := by
  cases k with
  | none =>
    change xs = ys at h
    simp [within,h]
  | some k =>
    change (∀ i < k, xs[i]? = ys[i]?) ∧ xs[k]? ≠ ys[k]? at h
    change n ≤ k ↔ _
    constructor
    · intro le
      exact funext fun i => h.1 i.val (Nat.lt_of_lt_of_le i.isLt le)
    · intro eq
      apply Nat.le_of_not_lt
      intro bad
      exact h.2 (congrFun eq ⟨k,bad⟩)

theorem instantiate {xs ys : List α} {k : Option Nat} (n : Nat) (h : boundary xs ys k)
    (le : within n k) {β : Type} (f : α → β) (zero : β) :
    (fun i => ((args xs n i).map f).getD zero) =
    (fun i => ((args ys n i).map f).getD zero) := by
  rw [(criterion n h).mp le]

inductive Block (n : Nat) : List α → List α → Prop
  | single (xs) : Block n xs xs
  | add {xs ys zs k} (prev : Block n xs ys) (cut : boundary ys zs k) (le : within n k) :
      Block n xs zs

theorem sameArgs {n : Nat} {xs ys : List α} (h : Block n xs ys) :
    args xs n = args ys n := by
  induction h with
  | single => rfl
  | add prev cut le ih => exact ih.trans ((criterion n cut).mp le)

def split [DecidableEq α] : List α → List α → Option Nat
  | [], [] => none
  | x :: xs, y :: ys => if x = y then (split xs ys).map Nat.succ else some 0
  | _, _ => some 0

theorem split_spec [DecidableEq α] (xs ys : List α) :
    boundary xs ys (split xs ys) := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp [split,boundary]
  | cons x xs ih =>
    cases ys with
    | nil => simp [split,boundary]
    | cons y ys =>
      by_cases h : x = y
      · subst y
        specialize ih ys
        rw [split,ite_eq_left rfl]
        cases e : split xs ys with
        | none =>
          rw [e] at ih
          change xs = ys at ih
          simp [boundary,ih]
        | some k =>
          rw [e] at ih
          change (∀ i < k, xs[i]? = ys[i]?) ∧ xs[k]? ≠ ys[k]? at ih
          change (∀ i < k + 1, (x::xs)[i]? = (x::ys)[i]?) ∧
            (x::xs)[k+1]? ≠ (x::ys)[k+1]?
          refine ⟨?_,ih.2⟩
          intro i hi
          cases i with
          | zero => rfl
          | succ j => exact ih.1 j (Nat.lt_of_succ_lt_succ hi)
      · simp [split,boundary,h]

theorem transfer {n : Nat} {xs ys : List α} (h : Block n xs ys)
    {D T P Q R : Type} (body : D → P) (goal : T → Q)
    (infer : P → (Fin n → Option α) → R) (check : R → Q → Bool)
    {d d' : D} {t t' : T} (hd : body d = body d') (ht : goal t = goal t') :
    check (infer (body d) (args xs n)) (goal t) =
    check (infer (body d') (args ys n)) (goal t') := by
  rw [hd,ht,sameArgs h]

theorem shorterFirst {more less short long : Nat} (m : less ≤ more) (s : short ≤ long) :
    more * short + less * long ≤ more * long + less * short := by
  obtain ⟨k,rfl⟩ := Nat.exists_eq_add_of_le m
  simp only [Nat.add_mul]
  have := Nat.mul_le_mul_left k s
  omega

end Projection
