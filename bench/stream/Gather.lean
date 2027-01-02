import Std.Tactic.BVDecide

namespace Gather

abbrev Word := BitVec 64

def above (m : Word) := m &&& (m + 1)
def ones (m : Word) := m ^^^ above m

theorem partition (m x : Word) :
    (ones m &&& above m) = 0 ∧
    (x &&& m) = ((x &&& ones m) ||| (x &&& above m)) ∧
    (ones m &&& (ones m + 1)) = 0 ∧
    (above m &&& (ones m + 1)) = 0 := by
  unfold ones above
  bv_decide

theorem nonterminal (m : Word) (h : above m ≠ 0) :
    ones m + 1 ≠ 0 ∧ (ones m + 1) < (above m &&& (-above m)) := by
  unfold ones above at *
  bv_decide

theorem gapBounds (start stop : Nat) (h : start < stop) (top : stop < 64) :
    (stop - start) % 64 = stop - start ∧ 0 < stop - start ∧
    stop - (stop - start) = start := by omega

abbrev Lane := Option (Bool × Bool)

def gather (f : Bool × Bool → Bool) (xs : List Lane) :=
  xs.filterMap (fun x => x.map f)

def packed (xs : List Lane) := xs.filterMap id

theorem both (xs : List Lane) :
    ((packed xs).map Prod.fst, (packed xs).map Prod.snd) =
    (gather Prod.fst xs, gather Prod.snd xs) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    cases x <;> simp [packed, gather] at ih ⊢ <;> exact ih

theorem gap (lo rest : List Lane) (n : Nat) :
    packed (lo ++ List.replicate n none ++ rest) = packed (lo ++ rest) := by
  have h : packed (List.replicate n none) = [] := by
    induction n with
    | zero => rfl
    | succ n ih =>
      rw [List.replicate_succ]
      exact ih
  simp only [packed, List.filterMap_append] at h ⊢
  rw [h, List.append_nil]

inductive Close : List Lane → List Lane → Prop
  | done (xs) : Close xs xs
  | step (lo rest ys) (n : Nat) (more : Close (lo ++ rest) ys) :
      Close (lo ++ List.replicate n none ++ rest) ys

theorem preserved {xs ys : List Lane} (h : Close xs ys) :
    (gather Prod.fst ys, gather Prod.snd ys) = (gather Prod.fst xs, gather Prod.snd xs) := by
  have eq : packed xs = packed ys := by
    induction h with
    | done => rfl
    | step lo rest ys n more ih => exact (gap lo rest n).trans ih
  rw [← both, ← both, eq]

end Gather
