import Init

namespace NameIndex

inductive Segment
  | text (s : String)
  | number (n : UInt64)
deriving DecidableEq

abbrev Path := List Segment
abbrev Entry := Path × Nat

def exact (q : Path) : List Entry → Option Nat
  | [] => none
  | (p, i) :: tail => if p = q then some i else exact q tail

def chain (slot : Path → Nat) (q : Path) (rows : List Entry) : List Entry :=
  rows.filter (fun r => decide (slot r.1 = slot q))

theorem chain_exact (slot : Path → Nat) (q : Path) (rows : List Entry) :
    exact q (chain slot q rows) = exact q rows := by
  induction rows with
  | nil => rfl
  | cons head rows ih =>
    rcases head with ⟨p, i⟩
    by_cases equal : p = q
    · subst p
      simp [chain, exact]
    · unfold chain at *
      by_cases same : slot p = slot q <;> simp [exact, same, equal, ih]

theorem reverse_chain (slot : Path → Nat) (q : Path) (rows : List Entry) :
    exact q (chain slot q rows.reverse) = exact q rows.reverse :=
  chain_exact slot q rows.reverse

theorem typed (n : UInt64) (s : String) (xs ys : Path) :
    Segment.text s :: xs ≠ Segment.number n :: ys := by
  simp

def capacity (n : Nat) : Nat :=
  if n ≤ 2048 then 1024 else if n ≤ 4096 then 2048 else 4096

theorem storage (n : Nat) :
    4 * (n + capacity n) ≤ 4 * (n + 4096) ∧
    (n ≤ 2048 → 4 * (n + 4096) - 4 * (n + capacity n) = 12288) := by
  unfold capacity
  split
  · omega
  · split <;> omega

end NameIndex
