import Init

namespace Scratch

def key (f a : Nat) := f * 4294967296 + a * 4

theorem range (f a : Nat) (hf : f < 1073741824) (ha : a < 1073741824) :
    key f a < 4611686018427387904 := by
  unfold key
  omega

theorem recover (f a : Nat) (ha : a < 1073741824) :
    key f a / 4294967296 = f ∧ key f a % 4294967296 / 4 = a := by
  unfold key
  omega

theorem unique (f a g b : Nat) (ha : a < 1073741824) (hb : b < 1073741824) :
    key f a = key g b ↔ f = g ∧ a = b := by
  constructor
  · intro eq
    have h := recover f a ha
    rw [eq] at h
    have j := recover g b hb
    exact ⟨h.1.symm.trans j.1, h.2.symm.trans j.2⟩
  · rintro ⟨rfl,rfl⟩
    rfl

def fingerprint (f a : Nat) : Nat :=
  (key f a * 0x9e3779b97f4a7c15 % 18446744073709551616) / 4294967296

theorem collision :
    key 96380 29632 ≠ key 49908 18263 ∧ fingerprint 96380 29632 = 1668902755 ∧
    fingerprint 49908 18263 = 1668902755 := by decide

def limit (n : Nat) := if n < 262144 then n * 2 / 3 else n - n / 4

theorem small (n used : Nat) (h : n < 262144) :
    used ≥ limit n ↔ (used + 1) * 3 > n * 2 := by
  simp [limit, h]
  omega

theorem room (n used : Nat) (h : 2048 ≤ n) (hu : used ≤ limit n) :
    used + 1 < (if used ≥ limit n then n * 2 else n) ∧
    used + 1 ≤ limit (if used ≥ limit n then n * 2 else n) := by
  have bounds (k : Nat) (hk : k ≥ 2048) : limit k < k ∧ k * 2 / 3 ≤ limit k := by
    unfold limit
    split <;> omega
  have := bounds n h
  have := bounds (n * 2) (by omega)
  split <;> omega

theorem reserve (held used : Nat) (lo : 262144 ≤ held) (hi : held ≤ 2097152)
    (h : used ≤ held) (active : used > held / 2) :
    used + (held * 8 - used) = held * 8 ∧ held * 8 ≤ 16777216 ∧
    used < held * 8 ∧ held * 8 < 16 * used := by
  omega

theorem epoch (base n i : Nat) (h : i < n) :
    base < base + i + 1 ∧ base + i + 1 ≤ base + n ∧ base + i + 1 - base - 1 = i := by
  omega

def pool (n : Nat) :=
  if 4194304 ≤ n ∧ n < 33554432 then 33554432 else 2 * n

theorem growPool (n need : Nat) (more : n < need) :
    n < max (pool n) need ∧ need ≤ max (pool n) need ∧
    max (pool n) need ≤ max (8 * n) need := by
  unfold pool
  split <;> omega

theorem packedSlot (base index : Nat) (hb : base < 2147483648) (hi : index < 1073741824) :
    base + index + 1 < 4294967296 := by
  omega

end Scratch
