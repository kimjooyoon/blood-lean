import Std

namespace Span

abbrev Ref := Option Nat
def bound : Ref → Nat
  | none => 0
  | some j => j + 1

def ordered (x y : Ref) (i : Nat) := bound x ≤ i ∧ bound y ≤ i
def fresh (x y : Ref) (i : Nat) := bound x = i ∨ bound y = i
def first (x y : Ref) := max (bound x) (bound y)

theorem earliest (x y : Ref) (i : Nat) (h : ordered x y i) (f : fresh x y i) :
    first x y = i := by
  unfold first
  unfold fresh at f
  unfold ordered at h
  omega

theorem noEarlier (x y : Ref) (i j : Nat) (f : fresh x y i) (smaller : j < i) :
    ¬ordered x y j := by
  unfold fresh at f
  unfold ordered
  omega

def recover (x y : Ref) (matchAt : Nat → Bool) (i : Nat) :=
  let j := first x y
  if j < i ∧ matchAt j then j else i

theorem lookup (x y : Ref) (matchAt : Nat → Bool) (i : Nat)
    (prev : ∀ j, j < i → matchAt j → ordered x y j ∧ fresh x y j) :
    (recover x y matchAt i = i ↔ ∀ j, j < i → matchAt j = false) ∧
    (∀ j, j < i → matchAt j → recover x y matchAt i = j) := by
  have found : ∀ j, j < i → matchAt j → recover x y matchAt i = j := by
    intro j lt hit
    obtain ⟨h, f⟩ := prev j lt hit
    simp [recover, earliest x y j h f, lt, hit]
  refine ⟨⟨?_, ?_⟩, found⟩
  · intro h j lt
    cases tag : matchAt j with
    | false => rfl
    | true => exact (Nat.ne_of_lt lt ((found j lt tag).symm.trans h)).elim
  · intro absent
    unfold recover
    dsimp
    split
    · rename_i hit
      have bad := absent _ hit.1
      simp [bad] at hit
    · rfl

theorem offset (x y : Ref) (a b : Nat) (ha : bound x = a + 1) (hb : bound y = b + 1) :
    4 * first x y = max (4 * a) (4 * b) + 4 := by
  unfold first
  omega

theorem sentinel (x : Ref) : first x none = bound x ∧ first none x = bound x := by
  simp [first, bound]

def room (n : Nat) := if n < 33554432 then n / 2 else n / 4 * 3

theorem space (n used more : Nat) (hn : 0 < n) (h : used + more ≤ room n) :
    used + more < n := by
  unfold room at h
  split at h <;> omega

end Span
