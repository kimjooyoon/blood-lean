import Std

namespace Redex

inductive Term where
  | atom (id : Nat)
  | lam (domain body : Term)
  | app (f a : Term)

def applyArgs (head : Term) (args : List Term) := args.foldl Term.app head

def unwind : Term → List Term → Term × List Term
  | .app f a, xs => unwind f (a :: xs)
  | h, xs => (h, xs)

theorem push (h : Term) (xs ys : List Term) :
    unwind (applyArgs h xs) ys = unwind h (xs ++ ys) := by
  induction xs generalizing h with
  | nil => rfl
  | cons a xs ih => exact ih (.app h a)

variable (inst : Term → List Term → Term)

def descend : Term → List Term → List Term → Term
  | .lam _ b, a :: more, used => descend b more (a :: used)
  | body, rest, used => applyArgs (inst body used.reverse) rest

def reference (e : Term) : Term :=
  match unwind e [] with
  | (.lam _ b, a :: xs) => descend inst b xs [a]
  | _ => e

def fused : Term → List Term → Term
  | .lam _ b, a :: xs => descend inst b xs [a]
  | h, xs => applyArgs h xs

theorem step (h : Term) (args : List Term) :
    fused inst h args = applyArgs h args ∨
    fused inst h args = reference inst (applyArgs h args) := by
  cases h with
  | atom | app => exact Or.inl rfl
  | lam d b =>
    cases args with
    | nil => exact Or.inl rfl
    | cons a args =>
      right
      unfold reference
      rw [push, List.append_nil]
      rfl

theorem recursor (rhs : Term) (params fields rest : List Term) :
    applyArgs (applyArgs (applyArgs rhs params) fields) rest =
    applyArgs rhs (params ++ fields ++ rest) := by
  simp [applyArgs]

theorem pair (v t : BitVec 32) :
    let r := v ++ t
    r.extractLsb' 32 32 = v ∧ r.extractLsb' 0 32 = t := by
  bv_decide

end Redex
