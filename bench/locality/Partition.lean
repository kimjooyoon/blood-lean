import Std

namespace Locality

inductive Reach (p : Nat → Nat) (n cap : Nat) : Nat → Nat → Prop where
  | zero : Reach p n cap 0 0
  | step {k i j} : Reach p n cap k i → i ≤ j → j ≤ n → p j ≤ p i + cap →
      Reach p n cap (k+1) j

structure Frontier (p : Nat → Nat) (n cap : Nat) (cut : Nat → Nat) : Prop where
  extend : ∀ i, i ≤ n → i ≤ cut i
  bound : ∀ i, i ≤ n → cut i ≤ n
  fit : ∀ i, i ≤ n → p (cut i) ≤ p i + cap
  last : ∀ i j, i ≤ j → j ≤ n → p j ≤ p i + cap → j ≤ cut i

def greedy (cut : Nat → Nat) : Nat → Nat
  | 0 => 0
  | k+1 => cut (greedy cut k)

variable {p : Nat → Nat} {n cap k j : Nat} {cut : Nat → Nat}

theorem reachable (spec : Frontier p n cap cut) (steps : Nat) :
    Reach p n cap steps (greedy cut steps) ∧ greedy cut steps ≤ n := by
  induction steps with
  | zero => exact ⟨.zero, Nat.zero_le _⟩
  | succ k ih =>
    have h := spec.bound _ ih.2
    exact ⟨.step ih.1 (spec.extend _ ih.2) h (spec.fit _ ih.2), h⟩

theorem dominates (mono : ∀ i j, i ≤ j → p i ≤ p j)
    (spec : Frontier p n cap cut) (r : Reach p n cap k j) :
    j ≤ greedy cut k := by
  induction r with
  | zero => exact Nat.le_refl _
  | @step t a b _ _ hn hcost ih =>
    change b ≤ cut (greedy cut t)
    by_cases h : b ≤ greedy cut t
    · exact Nat.le_trans h (spec.extend _ (reachable spec t).2)
    · exact spec.last _ _ (by omega) hn (Nat.le_trans hcost (Nat.add_le_add_right (mono a _ ih) _))

theorem feasible (mono : ∀ i j, i ≤ j → p i ≤ p j) (spec : Frontier p n cap cut) :
    Reach p n cap k n ↔ greedy cut k = n := by
  have ok := reachable spec k
  constructor
  · exact fun r => Nat.le_antisymm ok.2 (dominates mono spec r)
  · exact fun h => h ▸ ok.1

theorem relax {larger : Nat} (h : cap ≤ larger) (r : Reach p n cap k j) :
    Reach p n larger k j := by
  induction r with
  | zero => exact .zero
  | step _ h₁ h₂ h₃ ih => exact .step ih h₁ h₂ (Nat.le_trans h₃ (Nat.add_le_add_left h _))

theorem optimal (mono : ∀ i j, i ≤ j → p i ≤ p j)
    (r : Reach p n cap k n) (spec : Frontier p n (cap-1) cut) (fails : greedy cut k ≠ n) :
    Reach p n cap k n ∧ ∀ other, Reach p n other k n → cap ≤ other := by
  refine ⟨r, fun other alt => ?_⟩
  by_cases h : cap ≤ other
  · exact h
  · exact False.elim (fails ((feasible mono spec).mp (relax (by omega) alt)))

def bisect (p : Nat → Nat) (limit : Nat) : Nat → Nat → Nat → Nat
  | 0, lo, _ => lo
  | t+1, lo, hi =>
    if lo+1 < hi then
      let mid := lo+(hi-lo)/2
      if p mid ≤ limit then bisect p limit t mid hi else bisect p limit t lo mid
    else lo

theorem bisect_spec (mono : ∀ i j, i ≤ j → p i ≤ p j)
    (limit t lo hi : Nat) (fuel : hi-lo ≤ t+1) (ord : lo < hi) (fit : p lo ≤ limit) :
    let i := bisect p limit t lo hi
    lo ≤ i ∧ i < hi ∧ p i ≤ limit ∧ ∀ j < hi, p j ≤ limit → j ≤ i := by
  induction t generalizing lo hi with
  | zero => simp only [bisect]; exact ⟨Nat.le_refl _,ord,fit,fun j _ _ => by omega⟩
  | succ t ih =>
    simp only [bisect]
    split
    · let mid := lo+(hi-lo)/2
      split
      · rename_i yes
        obtain ⟨a,b,c,d⟩ := ih mid hi (by omega) (by omega) yes
        exact ⟨Nat.le_trans (by omega : lo ≤ mid) a,b,c,d⟩
      · rename_i no
        obtain ⟨a,b,c,d⟩ := ih lo mid (by omega) (by omega) fit
        refine ⟨a,Nat.lt_trans b (by omega : mid < hi),c,fun j _ ok => d j ?_ ok⟩
        by_cases early : j < mid
        · exact early
        · exact False.elim (no (Nat.le_trans (mono mid j (by omega)) ok))
    · exact ⟨Nat.le_refl _,ord,fit,fun j _ _ => by omega⟩

def upper (p : Nat → Nat) (n cap start : Nat) :=
  bisect p (p start + cap) (n-start) start (n+1)

theorem upper_spec (mono : ∀ i j, i ≤ j → p i ≤ p j) (size budget : Nat) :
    Frontier p size budget (upper p size budget) := by
  have h := fun i (hi : i ≤ size) =>
    bisect_spec mono (p i+budget) (size-i) i (size+1) (by omega) (by omega) (by omega)
  exact ⟨fun i hi => (h i hi).1,
    fun i hi => Nat.le_of_lt_succ (h i hi).2.1,
    fun i hi => (h i hi).2.2.1,
    fun i j _ _ fit => (h i (by omega)).2.2.2 j (by omega) fit⟩

def placed (cut : Nat → Nat) (n k s : Nat) := min (greedy cut s) (n-(k-s))

def Exact (p : Nat → Nat) (n cap k : Nat) (x : Nat → Nat) :=
  x 0 = 0 ∧ x k = n ∧ ∀ s < k, x s < x (s+1) ∧ p (x (s+1)) ≤ p (x s) + cap

theorem clamped (spec : Frontier p n cap cut) (hk : k ≤ n)
    (single : ∀ i < n, p (i+1) ≤ p i + cap) (s : Nat) (hs : s < k) :
    placed cut n k (s+1) = min (cut (placed cut n k s)) (n-(k-(s+1))) := by
  simp only [placed, greedy]
  by_cases h : greedy cut s ≤ n-(k-s)
  · rw [Nat.min_eq_left h]
  · have room : n-(k-s) < n := by omega
    have a := spec.last _ _ (Nat.le_succ _) room (single _ room)
    have b := spec.extend _ (reachable spec s).2
    rw [Nat.min_eq_right (Nat.le_of_not_le h)]
    omega

theorem construct (mono : ∀ i j, i ≤ j → p i ≤ p j) (spec : Frontier p n cap cut)
    (hk : k ≤ n) (single : ∀ i < n, p (i+1) ≤ p i + cap)
    (full : greedy cut k = n) : Exact p n cap k (placed cut n k) := by
  refine ⟨by simp [placed,greedy], by simp [placed,full], ?_⟩
  intro s hs
  rw [clamped spec hk single s hs]
  have before : placed cut n k s ≤ n-(k-s) := Nat.min_le_right _ _
  have room : placed cut n k s < n := by omega
  have progress := spec.last _ _ (Nat.le_succ _) room (single _ room)
  exact ⟨by omega, Nat.le_trans (mono _ _ (Nat.min_le_left _ _)) (spec.fit _ (by omega))⟩

theorem exact_reach {x : Nat → Nat} (ok : Exact p n cap k x) : Reach p n cap k n := by
  have bound : ∀ s ≤ k, x s ≤ n := by
    intro s hs
    have walk : ∀ t, s ≤ t → t ≤ k → x s ≤ x t := by
      intro t st tk
      induction t with
      | zero => have h : s = 0 := by omega
                rw [h]
                exact Nat.le_refl _
      | succ t ih =>
        by_cases last : s = t+1
        · exact Nat.le_of_eq (congrArg x last)
        · exact Nat.le_trans (ih (by omega) (by omega)) (Nat.le_of_lt (ok.2.2 t tk).1)
    exact Nat.le_trans (walk k hs (Nat.le_refl _)) (Nat.le_of_eq ok.2.1)
  have r : ∀ s ≤ k, Reach p n cap s (x s) := by
    intro s hs
    induction s with
    | zero => rw [ok.1]; exact .zero
    | succ t ih =>
      have h := ok.2.2 t hs
      exact .step (ih (by omega)) (Nat.le_of_lt h.1) (bound _ hs) h.2
  simpa only [ok.2.1] using r k (Nat.le_refl _)

theorem certificate (mono : ∀ i j, i ≤ j → p i ≤ p j)
    (hk : k ≤ n) (single : ∀ i < n, p (i+1) ≤ p i + cap)
    (ok : greedy (upper p n cap) k = n)
    (fails : greedy (upper p n (cap-1)) k ≠ n) :
    Exact p n cap k (placed (upper p n cap) n k) ∧
      ∀ other x, Exact p n other k x → cap ≤ other := by
  have valid := construct mono (upper_spec mono n cap) hk single ok
  exact ⟨valid,fun other _ alt =>
    (optimal mono (exact_reach valid) (upper_spec mono n (cap-1)) fails).2 other (exact_reach alt)⟩

end Locality
