import Std.Tactic.BVDecide

namespace Rows

abbrev Word := BitVec 64

def key (id level tag : Word) : Word :=
  (level &&& 0xffffffff00000000) ||| id ||| tag

theorem exact (i j u v a b : Word)
    (hi : i &&& 0xffffffff00000003 = 0) (hj : j &&& 0xffffffff00000003 = 0)
    (ha : a < 3) (hb : b < 3) :
    key i u a = key j v b ↔ i = j ∧ u >>> 32 = v >>> 32 ∧ a = b := by
  unfold key
  bv_decide

theorem complete (i j u v a b : Word) (x y : BitVec 128)
    (hi : i &&& 0xffffffff00000003 = 0) (hj : j &&& 0xffffffff00000003 = 0)
    (ha : a < 3) (hb : b < 3) :
    (key i u a = key j v b ∧ x = y) ↔
    i = j ∧ u >>> 32 = v >>> 32 ∧ a = b ∧ x = y := by
  rw [exact i j u v a b hi hj ha hb]
  simp only [and_assoc]

end Rows
