import Std

namespace Slot

abbrev Word := BitVec 32

def pack (hash place mask : Word) := hash &&& (~~~mask) ||| place
def unbox (entry mask : Word) := entry &&& mask
def passes (entry hash mask : Word) : Prop := (entry ^^^ hash) ≤ mask

theorem recover (hash place mask : Word) (fit : place &&& mask = place) :
    unbox (pack hash place mask) mask = place := by
  unfold pack unbox
  bv_decide

theorem occupied (hash place mask : Word) (fit : place &&& mask = place) (nz : place ≠ 0) :
    pack hash place mask ≠ 0 := by
  intro eq
  have h := recover hash place mask fit
  rw [eq] at h
  apply nz
  unfold unbox at h
  bv_decide

theorem noMiss (hash place mask : Word) (fit : place &&& mask = place) :
    passes (pack hash place mask) hash mask := by
  unfold passes pack
  bv_decide

theorem fitsMask (n place : Word) (pow : n &&& (n - 1) = 0) (bound : place < n) :
    place &&& (n - 1) = place := by
  bv_decide

theorem grow (hash place a b : Word) (ha : place &&& a = place) (hb : place &&& b = place) :
    unbox (pack hash place a) a = unbox (pack hash place b) b ∧
    passes (pack hash place b) hash b :=
  ⟨(recover hash place a ha).trans (recover hash place b hb).symm, noMiss hash place b hb⟩

theorem room (cap place : Nat) (pos : 0 < cap) (bound : place ≤ cap / 2 + cap / 8) :
    place < cap ∧ place < cap / 2 + cap / 8 + 1 := by omega

theorem bytes (cap : Nat) (eight : cap % 8 = 0) :
    4 * cap + 4 * (cap / 2 + cap / 8 + 1) = 13 * (cap / 2) + 4 := by omega

theorem threshold (reference trial : Nat) (pos : 0 < trial) :
    10000 ≤ reference / trial ↔ trial ≤ reference / 10000 := by
  rw [Nat.le_div_iff_mul_le pos, Nat.le_div_iff_mul_le (by decide : 0 < 10000), Nat.mul_comm]

end Slot
