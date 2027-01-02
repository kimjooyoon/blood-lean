import Std

namespace Trail

universe u v

variable {S : Type u} {A : Type v} (step : S → Option S) (eval : S → Nat → A)
  (valid : ∀ s t, step s = some t → ∀ n, eval s (n + 1) = eval t n)

inductive Path (next : S → Option S) : S → Nat → S → Prop where
  | nil (s) : Path next s 0 s
  | extend {s t u k} : Path next s k t → next t = some u → Path next s (k + 1) u

include valid in
theorem segment {s t : S} {k : Nat} (path : Path step s k t) (rest : Nat) :
    eval s (rest + k) = eval t rest := by
  induction path generalizing rest with
  | nil => rfl
  | @extend t u k path edge ih =>
    rw [show rest + (k + 1) = rest + 1 + k by omega, ih, valid _ _ edge]

include valid in
theorem resume {s t : S} {k : Nat} (path : Path step s k t) (count : Nat) (ok : k ≤ count) :
    eval s count = eval t (count - k) := by
  simpa [Nat.sub_add_cancel ok] using segment step eval valid path (count - k)

theorem unique {s t v : S} {k : Nat} (a : Path step s k t) (b : Path step s k v) : t = v := by
  induction a generalizing v with
  | nil => cases b; rfl
  | extend a edge ih =>
    cases b with
    | extend b other =>
      rw [ih b] at edge
      exact Option.some.inj (edge.symm.trans other)

theorem takePath {s t : S} {k : Nat} (path : Path step s k t) (n : Nat) (ok : n ≤ k) :
    ∃ u, Path step s n u := by
  induction path with
  | nil =>
    obtain rfl := Nat.eq_zero_of_le_zero ok
    exact ⟨_, .nil _⟩
  | @extend t u k path edge ih =>
    by_cases last : n = k + 1
    · subst n
      exact ⟨_, .extend path edge⟩
    · exact ih (by omega)

def extensions (known : Nat) : List Nat → Nat
  | [] => 0
  | n :: ns => n - known + extensions (max known n) ns

theorem work (queries : List Nat) (known : Nat) :
    known + extensions known queries = queries.foldl max known := by
  induction queries generalizing known with
  | nil => simp [extensions]
  | cons n ns ih =>
    rw [extensions, List.foldl_cons, ← ih]
    omega

end Trail
