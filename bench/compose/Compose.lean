import Std

namespace Compose

universe u v
variable {α : Type u} {β : Type v}

def extend (xs : List α) (ρ : Nat → α) (i : Nat) : α :=
  if h : i < xs.length then xs[i] else ρ (i - xs.length)

def direct (ρ : Nat → α) (fields : List α) (post : List Nat) (i : Nat) : α :=
  if h : i < post.length then ρ post[i] else
    if g : i - post.length < fields.length then fields[i - post.length]
    else ρ (i - (fields.length + post.length))

theorem selectors (ρ : Nat → α) (fields : List α) (post : List Nat) :
    extend (post.map ρ) (extend fields ρ) = direct ρ fields post := by
  funext i
  simp only [extend, direct, List.length_map, List.getElem_map]
  split
  · rfl
  · split
    · rfl
    · congr 1
      omega

def run (ρ : Nat → α) (args : List Nat) (k : List α → β) := k (args.map ρ)

theorem application (ρ : Nat → α) (fields : List α) (post args : List Nat) (k : List α → β) :
    run (extend (post.map ρ) (extend fields ρ)) args k = run (direct ρ fields post) args k := by
  rw [selectors]

theorem capture (ρ : Nat → α) (fields : List α) (post : List Nat) (locals : List α) :
    extend locals (extend (post.map ρ) (extend fields ρ)) =
      extend locals (direct ρ fields post) := by
  rw [selectors]

theorem shift (ρ : Nat → α) (fields : List α) (post : List Nat) (k extra i : Nat)
    (valid : i < k) :
    direct (fun n => ρ (extra+n)) fields post (post.length + fields.length + i) = ρ (extra+i) ∧
      extra+i < extra+k := by
  simp only [direct]
  split
  · omega
  · split
    · omega
    · exact ⟨congrArg ρ (by omega), by omega⟩

theorem reversed (n j : Nat) (ok : j < n) : n - 1 - (n - 1 - j) = j := by omega

end Compose
