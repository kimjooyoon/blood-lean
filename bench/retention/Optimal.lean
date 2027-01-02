import Std

namespace Retention

abbrev Offer := Nat × Nat

def units (xs : List Offer) := (xs.map Prod.fst).sum
def work (xs : List Offer) := (xs.map Prod.snd).sum

def allowed : List (List Offer) → List Offer → Bool
  | [], [] => true
  | r :: rs, x :: xs => decide (x ∈ r) && allowed rs xs
  | _, _ => false

def lower (p : Nat) : List (List Offer) → List Nat → Bool
  | [], [] => true
  | r :: rs, y :: ys => r.all (fun x => decide (y ≤ x.2 + p * x.1)) && lower p rs ys
  | _, _ => false

theorem dual {p : Nat} {rows : List (List Offer)} {xs : List Offer} {ys : List Nat}
    (h : allowed rows xs = true) (cert : lower p rows ys = true) :
    ys.sum ≤ work xs + p * units xs := by
  induction rows generalizing xs ys with
  | nil =>
    cases xs <;> cases ys <;> simp_all [allowed, lower, work, units]
  | cons r rs ih =>
    cases xs with
    | nil => simp [allowed] at h
    | cons x xs =>
      cases ys with
      | nil => simp [lower] at cert
      | cons y ys =>
        simp only [allowed, Bool.and_eq_true, decide_eq_true_eq] at h
        simp only [lower, Bool.and_eq_true, List.all_eq_true, decide_eq_true_eq] at cert
        have head := cert.1 x h.1
        have tail := ih h.2 cert.2
        change y + ys.sum ≤ x.2 + work xs + p * (x.1 + units xs)
        rw [Nat.mul_add]
        omega

theorem optimal {budget p : Nat} {rows : List (List Offer)} {ys : List Nat} {pick xs : List Offer}
    (cert : lower p rows ys = true)
    (tight : ys.sum = work pick + p * budget)
    (other : allowed rows xs = true) (size : units xs ≤ budget) : work pick ≤ work xs := by
  have a := dual other cert
  have b := Nat.mul_le_mul_left p size
  omega

theorem split_size (n w b : Nat) (block : w = n / 8) :
    2 * w * b + (n - 3 * w) * (2 * b) + w * (4 * b) = n * (2 * b) := by
  have small : 3 * w ≤ n := by omega
  rw [Nat.sub_mul, Nat.mul_left_comm n 2 b, Nat.mul_left_comm (3 * w) 2 b]
  have h := Nat.mul_le_mul_right b small
  rw [Nat.mul_assoc 2, Nat.mul_assoc 3] at *
  rw [Nat.mul_left_comm w 4 b]
  omega

end Retention
