import Std

namespace Inversion

def payload (word : BitVec 64) := word &&& BitVec.ofNat 64 (2 ^ 63 - 1)

def cursor (word : BitVec 64) : Nat → BitVec 64
  | 0 => payload word
  | k + 1 => cursor word k >>> 8

theorem advance (word : BitVec 64) (k : Nat) :
    cursor word k = payload word >>> (k * 8) := by
  induction k with
  | zero => simp [cursor]
  | succ k ih =>
    apply BitVec.eq_of_getLsbD_eq
    intro i _
    simp only [cursor, ih, BitVec.getLsbD_ushiftRight, Nat.succ_mul, Nat.add_assoc]

def lanes (word : BitVec 64) (block remaining : Nat) (diff : BitVec 8) :=
  (diff &&& ~~~((cursor word block).setWidth 8)) &&&
    BitVec.ofNat 8 (2 ^ min 8 remaining - 1)

theorem proofBit (word : BitVec 64) (i : Nat) :
    (payload word).getLsbD i = (word.getLsbD i && decide (i < 63)) := by
  simp only [payload, BitVec.getLsbD_and, BitVec.getLsbD_ofNat, Nat.testBit_two_pow_sub_one]
  by_cases h : i < 63
  · simp [h, show i < 64 by omega]
  · simp [h]

theorem exactLanes (word : BitVec 64) (block remaining : Nat) (diff : BitVec 8)
    (i : Nat) (valid : i < 8) :
    (lanes word block remaining diff).getLsbD i = true ↔
      diff.getLsbD i = true ∧ (63 ≤ block * 8 + i ∨ word.getLsbD (block * 8 + i) = false) ∧ i < remaining := by
  simp only [lanes, advance, BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_setWidth,
    BitVec.getLsbD_ushiftRight, proofBit, BitVec.getLsbD_ofNat, Nat.testBit_two_pow_sub_one]
  have live : i < min 8 remaining ↔ i < remaining := by omega
  by_cases v : block * 8 + i < 63
  · simp [valid, v, Nat.not_le.mpr v, live, and_assoc]
  · simp [valid, v, Nat.le_of_not_gt v, live]

theorem padding (word : BitVec 64) (block remaining : Nat) (diff : BitVec 8)
    (i : Nat) (pad : remaining ≤ i) :
    (lanes word block remaining diff).getLsbD i = false := by
  by_cases v : i < 8
  · exact Bool.eq_false_iff.mpr (fun h => Nat.not_lt.mpr pad ((exactLanes word block remaining diff i v).mp h).2.2)
  · exact BitVec.getLsbD_of_ge _ _ (Nat.le_of_not_gt v)

theorem everySlot (word : BitVec 64) (size : Nat) (diff : Nat → BitVec 8)
    (i : Nat) (valid : i < size) :
    let start := i / 8 * 8
    (lanes word (i / 8) (size - start) (diff start)).getLsbD (i % 8) = true ↔
      (diff start).getLsbD (i % 8) = true ∧ (63 ≤ i ∨ word.getLsbD i = false) := by
  have h : i / 8 * 8 + i % 8 = i := by omega
  have h' : i % 8 < size - i / 8 * 8 := by omega
  simp only [exactLanes _ _ _ _ _ (Nat.mod_lt i (by decide : 0 < 8)), h, h', and_true]

end Inversion
