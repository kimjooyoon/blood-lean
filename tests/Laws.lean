namespace BL

theorem eliminate (a b x p q : Int) (hp : 0 < p) (hq : 0 < q)
    (upper : a + p * x ≤ 0) (lower : b - q * x ≤ 0) :
    q * a + p * b ≤ 0 := by
  have u : a ≤ -(p * x) := by omega
  have l : b ≤ q * x := by omega
  have h := Int.add_le_add (Int.mul_le_mul_of_nonneg_left u (Int.le_of_lt hq))
    (Int.mul_le_mul_of_nonneg_left l (Int.le_of_lt hp))
  rw [Int.mul_neg, ← Int.mul_assoc, ← Int.mul_assoc, Int.mul_comm q p] at h
  omega

theorem round (x k d : Int) (hd : 0 < d) (h : d * x + k ≤ 0) :
    x + -(-k / d) ≤ 0 := by
  have le : x * d ≤ -k := by rw [Int.mul_comm]; omega
  have := (Int.le_ediv_iff_mul_le hd).mpr le
  omega

theorem negate (a : Int) (h : ¬ (1 - a ≤ 0)) : a ≤ 0 := by
  omega

end BL
