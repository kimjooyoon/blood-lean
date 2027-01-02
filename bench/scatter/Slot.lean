import Std

namespace Scatter

abbrev W := BitVec 64
abbrev Bucket := BitVec 13
def mul : W := 0xffffffff9e3779b1
def code (a pair tail : W) := (a ^^^ (tail >>> 2)) * mul + pair * 0xc103abebd5a8b785
def slot (w : W) : Bucket := (w >>> 32).truncate 13

theorem factor (a pair tail : W) :
    ((a ^^^ (tail >>> 2)) + pair * 0x9e3779b97f4a7c15) * mul = code a pair tail := by
  rw [BitVec.add_mul, BitVec.mul_assoc]
  rfl

theorem packed (x y : BitVec 32) :
    (y ++ x) = ((y.zeroExtend 64 <<< 32) ||| x.zeroExtend 64) := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [BitVec.getLsbD_append, BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft,
    BitVec.zeroExtend, BitVec.getLsbD_setWidth]
  by_cases h : i < 32
  · simp [h, hi]
  · simp [h, hi, show i - 32 < 64 by omega, show 32 ≤ i by omega]

def permute (offset salt x : Bucket) : Bucket := offset + (salt ^^^ x) * 0x19b1

theorem recover (offset salt x : Bucket) :
    salt ^^^ ((permute offset salt x - offset) * 3921) = x := by
  have cancel (t : Bucket) : offset + t - offset = t := by rw [BitVec.add_comm, BitVec.add_sub_cancel]
  unfold permute
  rw [cancel, BitVec.mul_assoc]
  have h : (0x19b1 : Bucket) * 3921 = 1 := by decide
  rw [h]
  simp [← BitVec.xor_assoc]

def fourth (third : BitVec 32) (x : Bucket) : W :=
  ((x.zeroExtend 32 <<< 2) ++ third)

private theorem mul32 (u : W) : u * (0x100000000 : W) = u <<< 32 := by
  apply BitVec.eq_of_toNat_eq
  rw [BitVec.toNat_mul, BitVec.toNat_shiftLeft, Nat.shiftLeft_eq]
  rfl

private theorem split (a : W) (third : BitVec 32) (x : Bucket) :
    a ^^^ (fourth third x >>> 2) =
    ((a ^^^ (third.zeroExtend 64 >>> 2)) &&& 0xffffe000ffffffff) +
    ((slot a ^^^ x).zeroExtend 64 * 0x100000000) := by
  have mask : (0xffffe000ffffffff : W) = ~~~(BitVec.ofNat 64 (2 ^ 13 - 1) <<< 32) := by decide
  rw [mask, mul32, BitVec.add_eq_or_of_and_eq_zero]
  all_goals
    apply BitVec.eq_of_getLsbD_eq
    intro i hi
    simp only [fourth, slot, BitVec.truncate, BitVec.zeroExtend, BitVec.getLsbD_and,
      BitVec.getLsbD_or, BitVec.getLsbD_not, BitVec.getLsbD_xor, BitVec.getLsbD_ushiftRight,
      BitVec.getLsbD_append, BitVec.getLsbD_shiftLeft, BitVec.getLsbD_setWidth,
      BitVec.getLsbD_ofNat, Nat.testBit_two_pow_sub_one]
    have f : i - 32 < 64 := by omega
    by_cases h : i < 32
    · by_cases g : 2 + i < 32
      · simp [hi, h, g, show 2 + i < 64 by omega]
      · simp [hi, h, g, show 2 + i - 32 < 2 by omega, BitVec.getLsbD_of_ge third _ (by omega : 32 ≤ 2 + i)]
    · have g : ¬ 2 + i < 32 := by omega
      have v : 32 + (i - 32) = i := by omega
      have e : 2 + i - 32 - 2 = i - 32 := by omega
      have y := BitVec.getLsbD_of_ge third (2+i) (by omega)
      by_cases k : i - 32 < 13
      · simp [hi, h, f, g, v, e, y, k, show 2 + i - 32 < 32 by omega, show ¬ 2 + i - 32 < 2 by omega, show i - 32 < 32 by omega]
      · simp [hi, h, f, g, v, e, y, k, BitVec.getLsbD_of_ge x (i-32) (by omega)]

private theorem projection (b v m n : Nat) (pos : 0 < m) (div : n ∣ m) :
    ((b + v * m % (m*m)) % (m*m)) / m % n = (b / m % n + v % n) % n := by
  rw [Nat.add_mod_mod, Nat.mod_mul_right_div_self, Nat.add_mul_div_right _ _ pos,
    Nat.mod_mod_of_dvd _ div]
  exact Nat.add_mod _ _ _

private theorem natSlot (x : W) :
    (slot x).toNat = x.toNat / 2^32 % 2^13 := by
  unfold slot
  rw [BitVec.toNat_setWidth, BitVec.toNat_ushiftRight, Nat.shiftRight_eq_div_pow]

private theorem place (v base : W) :
    slot (base + v * 0x100000000) = slot base + v.truncate 13 := by
  apply BitVec.eq_of_toNat_eq
  rw [natSlot, BitVec.toNat_add, BitVec.toNat_add, natSlot, BitVec.toNat_setWidth, BitVec.toNat_mul]
  exact projection base.toNat v.toNat (2^32) (2^13) (by decide) (Nat.pow_dvd_pow _ (by decide))

private theorem product (x : Bucket) :
    (x.zeroExtend 64 * mul).truncate 13 = x * 0x19b1 := by
  change ((x.setWidth 64 * mul).setWidth 13) = _
  rw [BitVec.setWidth_mul _ _ (by decide)]
  have h : (x.setWidth 64).setWidth 13 = x := by simp
  rw [h]
  rfl

def origin (a pair : W) (third : BitVec 32) : Bucket :=
  slot (((a ^^^ (third.zeroExtend 64 >>> 2)) &&& 0xffffe000ffffffff) * mul +
    pair * 0xc103abebd5a8b785)

theorem placement (a pair : W) (third : BitVec 32) (x : Bucket) :
    slot (code a pair (fourth third x)) = permute (origin a pair third) (slot a) x := by
  unfold code
  rw [split, BitVec.add_mul, BitVec.mul_assoc, BitVec.mul_comm (0x100000000 : W),
    ← BitVec.mul_assoc, BitVec.add_assoc, BitVec.add_comm _ (pair * _),
    ← BitVec.add_assoc, place, product]
  rfl

theorem separates (a pair : W) (third : BitVec 32) (x y : Bucket)
    (h : slot (code a pair (fourth third x)) = slot (code a pair (fourth third y))) : x = y := by
  rw [placement, placement] at h
  have e := congrArg (fun t => slot a ^^^ ((t - origin a pair third) * 3921)) h
  exact (recover _ _ x).symm.trans (e.trans (recover _ _ y))

def words (lo hi : BitVec 32) : W := hi ++ lo

def old (a pair : W) (_ : W) :=
  (a ^^^ ((pair >>> 32 <<< 30) ||| (pair &&& 0xffffffff))) * mul >>> 32

theorem samePrefix (a pair t u : W) : old a pair t = old a pair u := rfl

theorem collision :
    let a := code 9 (words 4 8) (words 12 16) >>> 32
    a = code 9 (words 4 8) (words 13 16) >>> 32 ∧
    a = code 9 (words 4 12) (words 12 190332608) >>> 32 ∧
    a = code 9 (words 4 8) (words 0 16) >>> 32 := by decide

theorem reindex (a p : W) (t : BitVec 32) (target : Bucket) :
    ∃ x : Bucket, slot (code a p (fourth t x)) = target ∧
      ∀ y : Bucket, slot (code a p (fourth t y)) = target → y = x := by
  let k := slot a ^^^ ((target - origin a p t) * 3921)
  have h : slot (code a p (fourth t k)) = target := by
    rw [placement]
    unfold k permute
    have cancel (z v : Bucket) : z ^^^ (z ^^^ v) = v := by simp [← BitVec.xor_assoc]
    have inv : (3921 : Bucket) * 0x19b1 = 1 := by decide
    rw [cancel, BitVec.mul_assoc, inv]
    simp only [show (1 : Bucket) = 1#13 from rfl, BitVec.mul_one]
    rw [BitVec.add_comm, BitVec.sub_add_cancel]
  exact ⟨k, h, fun x hx => separates _ _ _ x k (hx.trans h.symm)⟩

structure Key where
  scope : W
  pair : W
  tail : W
  deriving DecidableEq

def probe {α : Type} (table : Bucket → Option (Key × α)) (index : Key → Bucket)
    (k : Key) : Option α := do
  let (saved, value) ← table (index k)
  if saved = k then some value else none

theorem hit {α : Type} (table : Bucket → Option (Key × α)) (index : Key → Bucket)
    (k : Key) (v : α) (h : probe table index k = some v) :
    table (index k) = some (k, v) := by
  cases row : table (index k) with
  | none => simp [probe, row] at h
  | some r =>
    obtain ⟨key, value⟩ := r
    by_cases hk : key = k
    · simp [probe, row, hk] at h
      simp [hk, h]
    · simp [probe, row, hk] at h

end Scatter
