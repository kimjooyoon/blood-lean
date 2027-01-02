import Std.Tactic.BVDecide

namespace AgentPack

abbrev Word := BitVec 32

def fits (x : Word) : Prop := x &&& 0xffc00003 = 0

def lane (x y : Word) := x / 4 ||| (y / 4) * 1048576

def read (a b : Word) :=
  ((a &&& 1048575) * 4, (b &&& 1048575) * 4,
   ((a >>> 20) ||| ((b >>> 20) <<< 12)) * 4)

theorem accepted (x y : Word) :
    (x ||| y) &&& 0xffc00003 = 0 ↔ fits x ∧ fits y := by
  unfold fits
  bv_decide

theorem bounds (x : Word) : fits x ↔ x &&& 3 = 0 ∧ x < 4194304 := by
  unfold fits
  bv_decide

theorem restore (x y z : Word) (hx : fits x) (hy : fits y) (hz : fits z) :
    read (lane x z) (lane y (z >>> 12)) = (x, y, z) := by
  unfold fits at *
  unfold read lane
  simp only [Prod.mk.injEq]
  bv_decide

theorem disjoint (a b tag : BitVec 64) (ha : a &&& 3 = 0) (hb : b &&& 3 = 0) (ht : tag < 3) :
    (a ||| 3) ≠ (b ||| tag) ∧ ((a ||| 3) = (b ||| 3) ↔ a = b) := by
  bv_decide

theorem paired (i : Nat) (lo : 2 ≤ i) (hi : i ≤ 15) :
    (i - 1) % 16 = i - 1 ∧ (i - 2) % 16 = i - 2 ∧ i - 2 < i := by
  omega

theorem steps (f : α → β → α) (a : α) (v w : β) (xs : List β) :
    (v :: w :: xs).foldl f a = xs.foldl f (f (f a v) w) := rfl

end AgentPack
