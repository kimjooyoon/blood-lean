import Std

namespace Horner

abbrev W := BitVec 64
def mul : W := 0xffffffff9e3779b1

def step (v x : W) : W := x * mul + v
def push (p : W × W) (v : W) : W × W := (p.1 + p.2 * v, p.2 * mul)
def close (p : W × W) (head : W) : W := p.1 + p.2 * head
def seed (id : W) : W := id <<< 30
def slot (n : Nat) (w : W) : BitVec n := (w >>> 32).truncate n

theorem action (p : W × W) (v x : W) :
    close (push p v) x = close p (step v x) := by
  simp only [close, push, step, BitVec.mul_add, BitVec.mul_assoc, BitVec.add_assoc]
  rw [BitVec.mul_comm mul x, BitVec.add_comm (p.2 * v)]

theorem evaluate (xs : List W) (p : W × W) (x : W) :
    close (xs.foldl push p) x = close p (xs.foldr step x) := by
  induction xs generalizing p with
  | nil => rfl
  | cons v tail ih => rw [List.foldl_cons, List.foldr_cons, ih, action]

theorem fused (xs : List W) (id : W) :
    close (xs.foldl push (0, 1)) (seed id) = xs.foldr step (seed id) := by
  rw [evaluate]
  simp [close]

theorem shared (pre args : List W) (id : W) :
    close (args.foldl push (pre.foldl push (0, 1))) (seed id) =
    (pre ++ args).foldr step (seed id) := by
  rw [← List.foldl_append, fused]

private theorem projection (b v m n : Nat) (pos : 0 < m) (div : n ∣ m) :
    ((b + v * m % (m*m)) % (m*m)) / m % n = (b / m % n + v % n) % n := by
  rw [Nat.add_mod_mod, Nat.mod_mul_right_div_self, Nat.add_mul_div_right _ _ pos,
    Nat.mod_mod_of_dvd _ div]
  exact Nat.add_mod _ _ _

private theorem natSlot (n : Nat) (x : W) :
    (slot n x).toNat = x.toNat / 2^32 % 2^n := by
  unfold slot
  rw [BitVec.toNat_setWidth, BitVec.toNat_ushiftRight, Nat.shiftRight_eq_div_pow]

private theorem place {n : Nat} (hn : n ≤ 32) (v base : W) :
    slot n (base + v * 0x100000000) = slot n base + v.truncate n := by
  apply BitVec.eq_of_toNat_eq
  rw [natSlot, BitVec.toNat_add, BitVec.toNat_add, natSlot, BitVec.toNat_setWidth, BitVec.toNat_mul]
  exact projection base.toNat v.toNat (2^32) (2^n) (by decide) (Nat.pow_dvd_pow _ hn)

def scale (xs : List W) (d : W) : W := xs.foldr (fun _ b => b * mul) d

theorem offset (xs : List W) (x d : W) :
    xs.foldr step (x + d * 0x100000000) =
    xs.foldr step x + scale xs d * 0x100000000 := by
  induction xs with
  | nil => rfl
  | cons v tail ih =>
    simp only [List.foldr_cons, ih, step, scale, BitVec.add_mul]
    rw [BitVec.mul_assoc, BitVec.mul_comm (0x100000000 : W) mul, ← BitVec.mul_assoc,
      BitVec.add_assoc, BitVec.add_comm _ v, ← BitVec.add_assoc]

private theorem align (d : W) : seed (d <<< 2) = d * 0x100000000 := by
  unfold seed
  rw [← BitVec.shiftLeft_add]
  apply BitVec.eq_of_toNat_eq
  rw [BitVec.toNat_mul, BitVec.toNat_shiftLeft, Nat.shiftLeft_eq]
  rfl

def index (n : Nat) (xs : List W) (id : W) : BitVec n := slot n (xs.foldr step (seed id) * mul)

theorem placement {n : Nat} (hn : n ≤ 32) (xs : List W) (d : W) :
    index n xs (d <<< 2) = slot n (xs.foldr step 0 * mul) + (scale xs d * mul).truncate n := by
  unfold index
  rw [align, ← BitVec.zero_add (d * _), offset, BitVec.add_mul,
    BitVec.mul_assoc, BitVec.mul_comm (0x100000000 : W) mul, ← BitVec.mul_assoc, place hn]
  rfl

private theorem cancel {n : Nat} (hn : n ≤ 32) (x y : W)
    (e : (x * mul).truncate n = (y * mul).truncate n) :
    x.truncate n = y.truncate n := by
  have bound : n ≤ 64 := Nat.le_trans hn (by decide)
  let inv : W := 0x16597d0c0e8b2f51
  have h := congrArg (fun a : BitVec n => a * inv.setWidth n) e
  change (x * mul).setWidth n * inv.setWidth n = (y * mul).setWidth n * inv.setWidth n at h
  have u : mul * inv = 1 := by decide
  rw [← BitVec.setWidth_mul _ _ bound, ← BitVec.setWidth_mul _ _ bound,
    BitVec.mul_assoc, BitVec.mul_assoc, u] at h
  simpa using h

theorem separates {n : Nat} (hn : n ≤ 32) (xs : List W) (a b : W)
    (e : index n xs (a <<< 2) = index n xs (b <<< 2)) : a.truncate n = b.truncate n := by
  rw [placement hn, placement hn] at e
  rw [BitVec.add_comm, BitVec.add_comm (slot n _)] at e
  have m := congrArg (fun k : BitVec n => k - slot n (xs.foldr step 0 * mul)) e
  rw [BitVec.add_sub_cancel, BitVec.add_sub_cancel] at m
  have h := cancel hn _ _ m
  clear m e
  induction xs with
  | nil => exact h
  | cons v tail ih => exact ih (cancel hn (scale tail a) (scale tail b) h)

def prior (v x : W) : W := (x ^^^ v) * mul

private theorem low (xs : List W) (a b : W) :
    (xs.foldr prior (a <<< 2 <<< 32)).setWidth 34 =
    (xs.foldr prior (b <<< 2 <<< 32)).setWidth 34 := by
  induction xs with
  | nil =>
    rw [List.foldr_nil, List.foldr_nil, ← BitVec.shiftLeft_add, ← BitVec.shiftLeft_add,
      BitVec.setWidth_shiftLeft_of_le (by decide), BitVec.setWidth_shiftLeft_of_le (by decide),
      BitVec.shiftLeft_eq_zero (by decide), BitVec.shiftLeft_eq_zero (by decide)]
  | cons v tail ih =>
    simp only [List.foldr_cons, prior, BitVec.setWidth_mul _ _ (by decide : 34 ≤ 64),
      BitVec.setWidth_xor, ih]

theorem priorBucket (xs : List W) (a b : W) :
    slot 2 (xs.foldr prior (a <<< 2 <<< 32) * mul) =
    slot 2 (xs.foldr prior (b <<< 2 <<< 32) * mul) := by
  have h := low xs a b
  have aux (x : W) : slot 2 (x * mul) = slot 2 (((x * mul).setWidth 34).setWidth 64) := by
    apply BitVec.eq_of_getLsbD_eq
    intro i hi
    have h34 : 32 + i < 34 := by omega
    have h64 : 32 + i < 64 := by omega
    simp [slot, BitVec.truncate, BitVec.getLsbD_ushiftRight, hi, h34, h64]
  rw [aux, aux (xs.foldr prior (b <<< 2 <<< 32)),
    BitVec.setWidth_mul _ _ (by decide : 34 ≤ 64), BitVec.setWidth_mul _ _ (by decide : 34 ≤ 64), h]

end Horner
