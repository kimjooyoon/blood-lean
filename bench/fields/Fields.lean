import Std
import Lean.Expr

namespace Fields

universe u v
variable {α : Type u} {β : Type v}

def read (xs : List α) (i : Nat) : Option α := xs.reverse[i]?

theorem slot (xs : List α) (i : Nat) (ok : i < xs.length) :
    read xs i = some xs[xs.length - 1 - i] := by
  simp [read, List.getElem?_eq_getElem (show i < xs.reverse.length by simpa), List.getElem_reverse]

theorem inside (xs ys : List α) (i : Nat) (ok : i < ys.length) :
    read (xs ++ ys) i = read ys i := by
  simp only [read, List.reverse_append]
  exact List.getElem?_append_left (by simpa)

theorem outside (xs ys : List α) (i : Nat) (ok : ys.length ≤ i) :
    read (xs ++ ys) i = read xs (i - ys.length) := by
  simp only [read, List.reverse_append]
  rw [List.getElem?_append_right (by simpa : ys.reverse.length ≤ i), List.length_reverse]

def project (xs : List α) (indices : List Nat) := indices.map (read xs)

theorem demand (f : α → β) (xs : List α) (i : Nat) :
    read (xs.map f) i = (read xs i).map f := by
  unfold read
  rw [← List.map_reverse, List.getElem?_map]

theorem nested (f : α → β) (xs ys zs : List α) (indices : List Nat) :
    project (xs.map f ++ ys.map f ++ zs.map f) indices =
    (project (xs ++ ys ++ zs) indices).map (Option.map f) := by
  rw [← List.map_append, ← List.map_append]
  simp only [project, List.map_map]
  exact congrArg (fun g => List.map g indices) (funext (demand f (xs ++ ys ++ zs)))

def decode (value delayed : Nat → α) (x : Nat) :=
  if x % 2 = 0 then value x else delayed (x - 1)

theorem tags (value delayed : Nat → α) (n : Nat) :
    decode value delayed (4*n) = value (4*n) ∧
    decode value delayed (4*n + 1) = delayed (4*n) := by
  simp [decode, show (4*n) % 2 = 0 by omega, show (4*n + 1) % 2 ≠ 0 by omega]

theorem fits (top fields more i : Nat) (size : top + fields + more ≤ 16) (bound : i < more) :
    top ≤ top + fields + more - 1 - i ∧ top + fields + more - 1 - i < 16 := by omega

theorem replay (left limit remaining : Nat) (a : left < limit) (b : remaining ≤ limit) :
    left - min left (limit - remaining) = left - (limit - remaining) ∧
    (limit - remaining > left ↔ remaining < limit - left) := by omega

variable {n k m d : Nat}

abbrev Stack (α : Type u) (n : Nat) := Fin n → α

def extend (xs : Stack α n) (fields : Stack α k) (more : Fin m → Fin n) : Stack α (m + (k + n)) :=
  Fin.addCases (motive := fun _ => α) (xs ∘ more)
    (Fin.addCases (motive := fun _ => α) fields xs)

theorem extend_map (f : α → β) (xs : Stack α n) (fields : Stack α k) (more : Fin m → Fin n) :
    extend (f ∘ xs) (f ∘ fields) more = f ∘ extend xs fields more := by
  funext i
  induction i using Fin.addCases with
  | left j => simp [extend]
  | right j =>
    induction j using Fin.addCases with
    | left i => simp [extend]
    | right i => simp [extend]

inductive Path (α : Type u) : Nat → Nat → Nat → Type u where
  | done {n : Nat} : Path α n n 0
  | push {n k m out d : Nat} (fields : Stack α k) (more : Fin m → Fin n)
      (fits : m + (k + n) ≤ 16) (depth : d < 3)
      (next : Path α (m + (k + n)) out d) : Path α n out (d+1)

def run (f : α → β) {n k d : Nat} : Path α n k d → Stack β n → Stack β k
  | .done, xs => xs
  | .push fields more _ _ next, xs => run f next (extend xs (f ∘ fields) more)

theorem run_map (f : α → β) (p : Path α n k d) (xs : Stack α n) :
    run f p (f ∘ xs) = f ∘ run id p xs := by
  induction p with
  | done => rfl
  | push fields more _ _ next ih =>
    simp only [run, extend_map, Function.id_comp]
    exact ih _

def UsesOnly (mask : Fin m → Bool) (body : Stack β m → α) :=
  ∀ x y, (∀ i, mask i = true → x i = y i) → body x = body y

theorem select_path {γ : Type} (f : α → β) (p : Path α n k d) (xs : Stack α n)
    (slot : Fin m → Fin k) (mask : Fin m → Bool) (unused : β)
    (body : Stack β m → γ) (uses : UsesOnly mask body) :
    body (fun i => if mask i then f (run id p xs (slot i)) else unused) =
    body (run f p (f ∘ xs) ∘ slot) := by
  apply uses
  intro i hi
  simp [hi, run_map]

open Lean (Expr)

def free : Expr → Nat
  | .bvar i => 2^i
  | .app f a => free f ||| free a
  | .lam _ t b _ | .forallE _ t b _ => free t ||| (free b >>> 1)
  | .letE _ t v b _ => free t ||| free v ||| (free b >>> 1)
  | .mdata _ e | .proj _ _ e => free e
  | _ => 0

def under (ρ : Nat → Expr) : Nat → Expr
  | 0 => .bvar 0
  | i+1 => (ρ i).liftLooseBVars 0 1

def subst (ρ : Nat → Expr) : Expr → Expr
  | .bvar i => ρ i
  | .app f a => .app (subst ρ f) (subst ρ a)
  | .lam n t b k => .lam n (subst ρ t) (subst (under ρ) b) k
  | .forallE n t b k => .forallE n (subst ρ t) (subst (under ρ) b) k
  | .letE n t v b k => .letE n (subst ρ t) (subst ρ v) (subst (under ρ) b) k
  | .mdata md e => .mdata md (subst ρ e)
  | .proj n i e => .proj n i (subst ρ e)
  | e => e

def Agree (bits : Nat) (ρ σ : Nat → Expr) : Prop :=
  ∀ i, bits.testBit i = true → ρ i = σ i

variable {a b : Nat} {ρ σ : Nat → Expr}

theorem Agree.left (h : Agree (a ||| b) ρ σ) : Agree a ρ σ :=
  fun i hi => h i (by simp [Nat.testBit_or, hi])

theorem Agree.right (h : Agree (a ||| b) ρ σ) : Agree b ρ σ :=
  fun i hi => h i (by simp [Nat.testBit_or, hi])

theorem Agree.lift (h : Agree (b >>> 1) ρ σ) : Agree b (under ρ) (under σ) := by
  rintro (_ | i) hi
  · rfl
  · simp only [under, h i (by rwa [Nat.testBit_shiftRight, Nat.add_comm])]

theorem subst_agree (e : Expr) (h : Agree (free e) ρ σ) : subst ρ e = subst σ e := by
  induction e generalizing ρ σ with
  | bvar i => exact h i (by simp [free])
  | app f a ih ja =>
    simp only [free] at h
    simp only [subst, ih h.left, ja h.right]
  | lam n t b k it ib | forallE n t b k it ib =>
    simp only [free] at h
    simp only [subst, it h.left, ib h.right.lift]
  | letE n t v b k it iv ib =>
    simp only [free] at h
    simp only [subst, it h.left.left, iv h.left.right, ib h.right.lift]
  | mdata _ e ih | proj _ _ e ih => simp only [subst, ih h]
  | _ => rfl

def frame (outer : Nat → Expr) (xs : Stack Expr m) (i : Nat) :=
  if h : i < m then xs ⟨i,h⟩ else outer (i-m)

theorem mask_sound (e : Expr) (outer : Nat → Expr) :
    UsesOnly (m := m) (fun i => (free e).testBit i.val) (fun xs => subst (frame outer xs) e) := by
  intro x y same
  apply subst_agree
  intro i hi
  unfold frame
  split
  · exact same _ hi
  · rfl

theorem masked_subst (e : Expr) (outer : Nat → Expr) (f : α → Expr)
    (p : Path α n k d) (xs : Stack α n) (slot : Fin m → Fin k) (unused : Expr) :
    subst (frame outer (fun i : Fin m => if (free e).testBit i.val then f (run id p xs (slot i)) else unused)) e =
    subst (frame outer (run f p (f ∘ xs) ∘ slot)) e :=
  select_path f p xs slot _ unused _ (mask_sound e outer)

def needed (mask : UInt64) (i : Fin m) : Bool :=
  (mask >>> UInt64.ofNat i.val).toNat.testBit 0

theorem word_mask (bits : Nat) (args : m ≤ 15) (i : Fin m) :
    needed (UInt64.ofNat bits) i = bits.testBit i.val := by
  have small : i.val < 64 := by omega
  have bound : i.val < 2^64 := by omega
  simp only [needed, UInt64.toNat_shiftRight, UInt64.toNat_ofNat', Nat.testBit_shiftRight,
    Nat.mod_eq_of_lt bound, Nat.mod_eq_of_lt small, Nat.add_zero, Nat.testBit_mod_two_pow,
    decide_eq_true small, Bool.true_and]

theorem word_subst (e : Expr) (outer : Nat → Expr) (f : α → Expr)
    (p : Path α n k d) (xs : Stack α n) (slot : Fin m → Fin k) (unused : Expr) (args : m ≤ 15) :
    subst (frame outer (fun i : Fin m => if needed (UInt64.ofNat (free e)) i then f (run id p xs (slot i)) else unused)) e =
    subst (frame outer (run f p (f ∘ xs) ∘ slot)) e := by
  simp only [word_mask _ args]
  exact masked_subst e outer f p xs slot unused

private def boundaries : List Nat := [60,61,62,63,64,65,126,127,128,4095]

private def oracle (m : Nat) : Option (Nat × Nat) := do
  let mut calls := 0
  let mut probes := 0
  let term := fun i : Fin m => Expr.app (.bvar i.val) (.lit (.natVal i.val))
  let vals := Array.ofFn term
  let seed := Expr.const `g []
  for i in List.range 19 ++ boundaries do
    let x := Expr.bvar i
    let y := Expr.bvar (18-i)
    let call := Expr.app seed x
    let pair := Expr.app call y
    let abs := Expr.lam `x y pair .default
    let pi := Expr.forallE `y x abs .implicit
    let val := Expr.letE `z pi pair abs false
    let cases := [x, y, call, pair, abs, pi, val, .mdata {} val, .proj `p 0 val,
      .fvar ⟨`a⟩, .mvar ⟨`b⟩, .sort .zero, .lit (.strVal "s")]
    for e in cases do
      if subst Expr.bvar e != e then failure
      if subst (frame Expr.bvar term) e != e.instantiate vals then failure
      calls := calls + 1
      for j in List.range 20 ++ boundaries do
        probes := probes + 1
        if (free e).testBit j != e.hasLooseBVar j then failure
  return (calls, probes)

#eval show IO Unit from do
  let slots := List.range 16
  let some counts := slots.mapM oracle | throw (IO.userError "mask_oracle")
  let calls := (counts.map Prod.fst).sum
  let probes := (counts.map Prod.snd).sum
  IO.println ("{\"slots\":" ++ toString slots ++ ",\"instantiations\":" ++ toString calls ++
    ",\"probes\":" ++ toString probes ++ "}")

end Fields
