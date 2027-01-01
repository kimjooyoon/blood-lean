import Std.Tactic.BVDecide

namespace Packed

abbrev Word := BitVec 32

def fits (x y : Word) : Prop := (x ||| y) &&& 0xfffc0003 = 0

def encode (x y : Word) : Word := x / 4 ||| (y * 16384)

def decode (v : Word) : Word × Word := ((v &&& 65535) * 4, (v >>> 16) * 4)

theorem roundtrip (x y : Word) (h : fits x y) : decode (encode x y) = (x, y) := by
  unfold fits at h
  unfold encode decode
  apply Prod.ext <;> simp only <;> bv_decide

theorem exact (x y x' y' : Word) (h : fits x y) (h' : fits x' y')
    (same : encode x y = encode x' y') : (x, y) = (x', y') := by
  rw [← roundtrip x y h, same, roundtrip x' y' h']

theorem bounds (x y : Word) : fits x y ↔
    x &&& 3 = 0 ∧ y &&& 3 = 0 ∧ x < 262144 ∧ y < 262144 := by
  unfold fits
  bv_decide

theorem tagged (a b : BitVec 64) (ha : a &&& 1 = 0) (hb : b &&& 1 = 0) :
    (a ||| 1) ≠ b ∧ ((a ||| 1) = (b ||| 1) ↔ a = b) := by
  bv_decide

end Packed
