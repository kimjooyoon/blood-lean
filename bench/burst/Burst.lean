import Std

namespace Burst

theorem append_read {α : Type} (past buf tail : List α) (n : Nat) :
    past ++ buf ++ tail = past ++ (buf ++ tail.take n) ++ tail.drop n := by
  simp [List.append_assoc]

theorem can_read (held cap lim : Nat) (room : held < cap) (nonzero : 0 < lim) :
    0 < min (cap - held) lim ∧ held + min (cap - held) lim ≤ cap := by
  omega

theorem advance (held cap lim got : Nat) (room : held < cap)
    (actual : got ≤ min (cap - held) lim) (read : 0 < got) :
    held + got ≤ cap ∧ cap - (held + got) < cap - held := by
  omega

theorem eof {α : Type} (tail : List α) (k : Nat) (pos : 0 < k)
    (stop : (tail.take k).length = 0) : tail = [] := by
  cases tail with
  | nil => rfl
  | cons a xs => cases k <;> simp_all

theorem tail_size {α : Type} (xs : List α) (cap : Nat) :
    (xs.take cap).length < cap ↔ (xs.length < cap ∧ xs.drop cap = []) := by
  simp only [List.length_take]
  constructor
  · intro h
    exact ⟨by omega, List.drop_eq_nil_of_le (by omega)⟩
  · rintro ⟨h, _⟩
    omega

inductive Packed {α : Type} (cap : Nat) : List α → List (List α) → Prop
  | empty : Packed cap [] []
  | tail (last : List α) (nonempty : 0 < last.length) (short : last.length < cap) :
      Packed cap last [last]
  | full (head : List α) {xs parts} (size : head.length = cap) (rest : Packed cap xs parts) :
      Packed cap (head ++ xs) (head :: parts)

theorem conserved {α : Type} {cap : Nat} (pos : 0 < cap) {xs : List α} {parts : List (List α)}
    (h : Packed cap xs parts) :
    parts.flatten = xs ∧ xs.length ≤ parts.length * cap ∧ parts.length * cap < xs.length + cap := by
  induction h with
  | empty => simp [pos]
  | tail last nonempty short => simp; omega
  | full head size _ ih =>
    simp only [List.flatten_cons, ih.1, List.length_append, List.length_cons, Nat.add_mul, Nat.one_mul]
    exact ⟨trivial, by omega⟩

theorem feed_count {α : Type} {cap : Nat} (pos : 0 < cap) {xs : List α} {parts : List (List α)}
    (h : Packed cap xs parts) (n : Nat)
    (lo : xs.length ≤ n * cap) (hi : n * cap < xs.length + cap) : parts.length = n := by
  obtain ⟨_, lower, upper⟩ := conserved pos h
  rcases Nat.lt_trichotomy parts.length n with lt | eq | gt
  · have le := Nat.mul_le_mul_right cap (show parts.length + 1 ≤ n from lt)
    rw [Nat.add_mul, Nat.one_mul] at le
    omega
  · exact eq
  · have le := Nat.mul_le_mul_right cap (show n + 1 ≤ parts.length from gt)
    rw [Nat.add_mul, Nat.one_mul] at le
    omega

example {xs : List UInt8} {parts} (n : xs.length = 6744548877)
    (h : Packed 1048576 xs parts) : parts.flatten = xs ∧ parts.length = 6433 :=
  ⟨(conserved (by decide) h).1, feed_count (by decide) h 6433 (by omega) (by omega)⟩

def moves (initial : Nat) : Nat → Nat
  | 0 => 0
  | k + 1 => moves initial k + initial * 4 ^ k

theorem rehash_bound (initial k : Nat) :
    3 * moves initial k + initial = initial * 4 ^ k := by
  induction k with
  | zero => simp [moves]
  | succ k ih =>
    rw [moves, Nat.pow_succ, ← Nat.mul_assoc]
    omega

theorem reserve (held used : Nat) (cap : held ≤ 33554432) (ok : used ≤ held) :
    used + (held * 4 - used) = held * 4 ∧ held * 4 * 32 ≤ 4294967296 := by
  omega

theorem table (slots : Nat) (lo : 262144 ≤ slots) (hi : slots ≤ 16777216) :
    slots < slots * 4 ∧ slots * 4 * 16 ≤ 1073741824 := by
  omega

end Burst
