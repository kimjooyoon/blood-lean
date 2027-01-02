import Std

namespace Fields

universe u v
variable {α : Type u} {β : Type v}

def read (xs : List α) (i : Nat) : Option α := xs.reverse[i]?

theorem slot (xs : List α) (i : Nat) (ok : i < xs.length) :
    read xs i = some xs[xs.length - 1 - i] := by
  simp [read, List.getElem?_eq_getElem (show i < xs.reverse.length by simpa), List.getElem_reverse]

theorem inside (xs ys : List α) (i : Nat) (ok : i < ys.length) :
    read (xs ++ ys) i = read ys i := by
  simp only [read, List.reverse_append]
  exact List.getElem?_append_left (by simpa)

theorem outside (xs ys : List α) (i : Nat) (ok : ys.length ≤ i) :
    read (xs ++ ys) i = read xs (i - ys.length) := by
  simp only [read, List.reverse_append]
  rw [List.getElem?_append_right (by simpa : ys.reverse.length ≤ i), List.length_reverse]

def project (xs : List α) (indices : List Nat) := indices.map (read xs)

theorem demand (f : α → β) (xs : List α) (i : Nat) :
    read (xs.map f) i = (read xs i).map f := by
  unfold read
  rw [← List.map_reverse, List.getElem?_map]

theorem nested (f : α → β) (xs ys zs : List α) (indices : List Nat) :
    project (xs.map f ++ ys.map f ++ zs.map f) indices =
    (project (xs ++ ys ++ zs) indices).map (Option.map f) := by
  rw [← List.map_append, ← List.map_append]
  simp only [project, List.map_map]
  exact congrArg (fun g => List.map g indices) (funext (demand f (xs ++ ys ++ zs)))

def decode (value delayed : Nat → α) (x : Nat) :=
  if x % 2 = 0 then value x else delayed (x - 1)

theorem tags (value delayed : Nat → α) (n : Nat) :
    decode value delayed (4*n) = value (4*n) ∧
    decode value delayed (4*n + 1) = delayed (4*n) := by
  simp [decode, show (4*n) % 2 = 0 by omega, show (4*n + 1) % 2 ≠ 0 by omega]

theorem fits (top fields more i : Nat) (size : top + fields + more ≤ 16) (bound : i < more) :
    top ≤ top + fields + more - 1 - i ∧ top + fields + more - 1 - i < 16 := by omega

theorem replay (left limit remaining : Nat) (a : left < limit) (b : remaining ≤ limit) :
    left - min left (limit - remaining) = left - (limit - remaining) ∧
    (limit - remaining > left ↔ remaining < limit - left) := by omega

end Fields
