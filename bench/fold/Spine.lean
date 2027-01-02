import Std

namespace Fold

variable {α : Type} (R : α → α → Prop) (op : α → α → α)

theorem spine
    (congr : ∀ {x y a b}, R x y → R a b → R (op x a) (op y b))
    (xs : List (α × α)) (x y : α) (seed : R x y)
    (args : ∀ p ∈ xs, R p.1 p.2) :
    R ((xs.map Prod.fst).foldl op x) ((xs.map Prod.snd).foldl op y) := by
  induction xs generalizing x y with
  | nil => exact seed
  | cons p ps ih =>
    exact ih _ _ (congr seed (args p (by simp))) (fun q h => args q (by simp [h]))

theorem join (σ : α → α) (app : ∀ f a, σ (op f a) = op (σ f) (σ a))
    (args rest : List α) (h : α) :
    rest.foldl op (σ (args.foldl op h)) = (args.map σ ++ rest).foldl op (σ h) := by
  induction args generalizing h with
  | nil => rfl
  | cons a xs ih =>
    simp only [List.foldl_cons, List.map_cons, List.cons_append, ih, app]

theorem rollback (remaining given used : Nat) (cap : given ≤ remaining / 2)
    (within : used ≤ given) :
    remaining - (given - (given - used)) = remaining - used ∧
    remaining / 2 ≤ remaining - used := by
  omega

end Fold
