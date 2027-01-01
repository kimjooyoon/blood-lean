namespace Golden

universe u v

abbrev Carrier (α : Sort u) := α
opaque tokenNat (x : Nat) : Nat := x
def pairUp : Nat × Nat := (2, 3)
def small (n : Nat) := n.succ
def strict ⦃α : Sort u⦄ (x : α) : α := x
def choose {α : Type u} [Inhabited α] : α := default

theorem α₀ {α : Type u} (x : α) : (id ∘ id) x = x := rfl

theorem binders ⦃α : Type u⦄ [Inhabited α] : strict (choose (α := α)) = default := rfl
theorem beta (f : Nat → Nat) (x : Nat) : (fun y => f y) x = f x := rfl
theorem zeta (x : Nat) : (let y := x; small y) = x.succ := rfl
theorem eta {α : Sort u} {β : α → Sort v} (f : (x : α) → β x) : (fun x => f x) = f := rfl
theorem imax (α : Sort u) (β : α → Sort v) : ((a : α) → β a) = ((a : α) → β a) := rfl
theorem max (α : Type u) (β : Type v) : Carrier (α × β) = (α × β) := rfl
theorem opaqueUse (n : Nat) : tokenNat n = tokenNat n := rfl
theorem proj : pairUp.2 = 3 := rfl
theorem structEta (s : Nat × Nat) : (s.fst, s.snd) = s := rfl
theorem irrelevance {p : Prop} (a b : p) : a = b := rfl
theorem transport {α : Sort u} {a : α} (h : a = a) : h = rfl := rfl
theorem propExt (p q : Prop) (h : p ↔ q) : p = q := propext h
theorem choice {α : Sort u} (h : Nonempty α) : Classical.choice h = Classical.choice h := rfl
theorem quotSound {α : Sort u} (r : α → α → Prop) (a b : α) (h : r a b) :
    Quot.mk r a = Quot.mk r b := Quot.sound h
theorem lift {α : Sort u} (a : α) :
    Quot.lift (fun x : α => x) (fun _ _ h => h) (Quot.mk Eq a) = a := rfl

inductive Tree (α : Type u) where
  | tip : α → Tree α
  | fork : Tree α → Tree α → Tree α

def first : Tree α → α
  | .tip x => x
  | .fork l _ => first l

theorem iota (x y : α) : first (.fork (.tip x) (.tip y)) = x := rfl

inductive Indexed : Nat → Type where
  | raw : Indexed 0
  | up : Indexed n → Indexed n.succ

theorem dependent (n : Nat) (x : Indexed n) : Indexed.up x = Indexed.up x := by
  cases x <;> rfl

mutual
  inductive Even where
    | zero : Even
    | next : Odd → Even
  inductive Odd where
    | next : Even → Odd
end

theorem mutualStep : Odd.next Even.zero = Odd.next Even.zero := rfl
theorem stringLit : "증명🍃" = "증명🍃" := rfl
theorem wideLit : (18446744073709551617 : Nat) = Nat.succ 18446744073709551616 := rfl

class Wrap (α : Type u) where
  put : α → α

instance : Wrap Nat where
  put n := n

local notation "⌜" x "⌝" => Wrap.put x
macro "keep!" e:term : term => `(let a := $e; a)

theorem expanded (n : Nat) : (keep! ⌜n⌝) = n := by
  calc
    _ = ⌜n⌝ := rfl
    _ = n := rfl

theorem sequencing (x : Nat) : (do let y ← some x; pure y : Option Nat) = some x := rfl

section
variable {p q r : Prop}

theorem distrib : (p ∧ q) ∨ (p ∧ r) ↔ p ∧ (q ∨ r) := by
  constructor
  · rintro (⟨hp, hq⟩ | ⟨hp, hr⟩)
    · exact ⟨hp, .inl hq⟩
    · refine ⟨hp, ?_⟩
      right
      assumption
  · intro h
    obtain ⟨hp, rest⟩ := h
    rcases rest with hq | hr
    · left
      exact ⟨hp, hq⟩
    · apply Or.inr
      exact And.intro hp hr

theorem transportNot (h : p ↔ q) : ¬ p → ¬ q := by
  intro hp hq
  have hp' := h.mpr hq
  contradiction

theorem curry (h : p → q → r) (hp : p) (hq : q) : r := by
  specialize h hp
  apply h
  exact hq

theorem doubleNeg (h : ¬¬p) : p := by
  classical
  by_cases hp : p
  · exact hp
  · exact False.elim (h hp)

theorem witness (a : Nat) : ∃ x : Nat, x = a ∧ (∀ y, y = a → y = x) := by
  exists a
  constructor
  · rfl
  · intro y hy
    subst y
    rfl

end

section
variable {α β : Type} (f : α → β) (x y : α)

theorem congruence (h : x = y) : f y = f x := by
  symm
  rw [h]

theorem unchanged (h : x = y) : x = y := by
  revert h
  exact fun e => e

theorem mapEither (a : α ⊕ β) : (match a with | .inl t => Sum.inl t | .inr u => Sum.inr u) = a := by
  cases a with
  | inl => rfl
  | inr => rfl

theorem record (n : Nat) : ({ fst := n, snd := n } : Nat × Nat).fst = n := rfl

theorem filtering (b : Bool) : (if b then true else false) = b := by
  cases b <;> decide

theorem literals : ([true, false] : List Bool) = true :: false :: [] := rfl

theorem computation : ((fun n : Nat => n) <| 5 + 2 * 3) = 11 := rfl

theorem empty (h : False) : α = β := by
  exfalso
  exact h

theorem induction (n : Nat) : 0 + n = n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change (0 + n).succ = n.succ
    exact congrArg Nat.succ ih

end

section

local infixl:68 " ⊞ " => Nat.add
local syntax "twice! " term:max : term
macro_rules
  | `(twice! $x) => `($x ⊞ $x)

set_option autoImplicit false in
theorem macroRule (n : Nat) : twice! n = 2 * n := by
  exact (Nat.two_mul n).symm

open Nat in
theorem conditional (n m : Nat) (h : n < m) :
    (if h' : n < m then (⟨n, h'⟩ : Fin m).val else m) = n := by
  split
  · rfl
  · contradiction

theorem arithmetic : (2 : Nat) ^ 4 / 2 % 5 - 1 = 2 ∧ 0 < 3 ∧ 1 ≤ 1 ∧ 3 > 0 ∧ 4 ≥ 2 := by
  repeat' constructor

theorem bits : ((3 : Nat) &&& 1) ||| (1 <<< 2) ^^^ (8 >>> 3) = 5 := by decide

theorem props (p : Prop) : True ∧ (p → p) ∧ ¬ False := by
  and_intros
  · trivial
  · intros; assumption
  · intro e; nomatch e

theorem instances : Subsingleton (Option Empty → Unit) := by infer_instance

theorem predicate (b : Bool) : (b && !b || (b == false)) = !b := by
  cases b
  all_goals rfl

theorem sigma (n : Nat) :
    (⟨n, rfl⟩ : { a : Nat // a = n }).val = (⟨n, n⟩ : Σ _ : Nat, Nat).1 := rfl

theorem optional (n : Nat) :
    ((some n >>= fun x => some (x + 1)) <|> none) = ((· + 1) <$> some n) := rfl

theorem lists (n : Nat) : ([n] ++ [n])[0]? = some n ∧ n ∈ [n] ∧ n ∉ ([] : List Nat) := by
  simp

theorem arrays (n : Nat) : #[n, n][1] = n ∧ #[n][0]! = n := by exact ⟨rfl, rfl⟩

theorem pipeline (f g : Nat → Nat) : (f ∘ g) = (fun x => (g <| x) |> f) := by
  funext x
  dsimp [Function.comp]

theorem depend (n : Nat) : ∀ x : Nat, n = x → small n = x.succ := by
  intro x h
  unfold small
  congr 1

theorem forallCongr (P Q : Nat → Prop) (h : ∀ n, P n ↔ Q n) :
    (∀ n, P n) ↔ (∀ n, Q n) := by
  constructor
  case mp =>
    intro hp a
    exact (h _).mp (hp a)
  case mpr =>
    intro hq a
    exact (h _).mpr (hq a)

theorem substitution (a b c : Nat) (h : a = b) (g : b = c) : c = a := by
  subst_vars
  rfl

theorem equalities (a b c : Nat) (h : a = b) (g : b = c) : a = c := by
  conv => lhs; rw [h]
  simpa only using g

theorem emptySum {α : Type} (x : Empty ⊕ α) : Nonempty α := by
  cases x
  next e => exact e.elim
  next a => exact ⟨a⟩

theorem chained (p q : Prop) (f : p → q) (a : p) : q := by
  suffices p from f this
  solve_by_elim

end

/-! -/

section
variable (P : Nat → Prop) (h : ∀ n, P n)

include h
theorem bounded : ∀ m < 2, ∃ n < 3, P n ∧ n ≠ 3 := by
  intro m hm
  let j := m + 1
  refine ⟨j, ?_, h j, ?_⟩ <;> omega

omit h
theorem moved (a b : Nat) (e : a = b) (ha : P a) : P b :=
  have lifted : P b := e ▸ ha
  lifted

theorem symmetric (p q : Prop) (hp : p) (e : p ↔ q) : q := by
  simp_all

#guard_msgs (drop info) in
#print axioms Golden.bounded

end

section

universe w z

def alter (n : Nat) : Nat := n + 0

theorem atId (n : Nat) : n = n := by
  guard_target =ₛ n = n
  apply_rfl

theorem atDelta (a : Nat) : alter a = a := by
  delta alter
  rfl

theorem atLet (x : Nat) : (let a := x; (fun y => y) a) = x := show x = x from rfl
theorem atIota (n : Nat) : first (.fork (.tip n) (.tip 0)) = n := by rfl'
theorem atProj (n : Nat) : (n, 0).fst = n := by with_reducible rfl
theorem atQuot (x : Nat) :
    Quot.lift id (fun a b (h : a = b) => h) (Quot.mk Eq x) = x := by rfl
theorem atOpaque (x : Nat) : tokenNat x = tokenNat x := by
  fail_if_success unfold tokenNat
  rfl
theorem atSucc (x : Nat) : x.succ = x.succ := by
  first | rfl | fail
theorem atImplicit {n : Nat} : n = n := by
  with_unfolding_all rfl

theorem atProp (p : Prop) (h : p) : p := by
  guard_hyp h : p
  exact h

theorem atPropLet (s : Prop) : s → (have t := s; t) := by
  intro h
  change s
  apply_assumption

theorem atLogic (p : Prop) : p → True ∧ p := by
  intro h
  refine' And.intro _ h
  exact True.intro

theorem atSort (X : Sort w) (y : X) : y = y := by
  with_reducible_and_instances rfl

theorem atSortAlias (T : Sort z) (a : T) : @id.{z} T a = a := by
  change a = a
  with_unfolding_none rfl

theorem atMax (A : Type w) (B : Type z) : (A × B) = (A × B) := by
  exact Eq.refl _

theorem atRight (A : Type w) (B : Type z) : (B × A) = (B × A) := by
  exact Eq.refl _

theorem atFun (f : Nat → Nat) : (fun n => f n) = f := by
  ext a
  rfl

theorem atFunPlain (g : Nat → Nat) : g = g := by
  try rfl
  done

theorem atPair (p : Nat × Bool) : (p.1, p.2) = p := by
  cases p
  rename_i a b
  rfl

theorem atPairPlain (p : Nat × Bool) : p = p := by
  generalize p = q
  rfl

theorem atProof (p : Prop) (h _k : p) : h = h := by rfl

theorem atNumber : 3 + 2 = 5 := by decide +kernel
theorem atNumberPlain : (5 : Nat) = 5 := by cbv
theorem atWide : (18446744073709551617 : Nat) = 18446744073709551617 := by decide
theorem atString : "증명🍂" = "증명🍂" := by decide

end

section

theorem «branch.node» (n : Nat) : n = n := by
  show n = n
  exact atId n

theorem branch.node (n : Nat) : n + 1 = n.succ := by
  change n.succ = n.succ
  exact «branch.node» n.succ

theorem «증명 이름» (k : Nat) : k = k := by
  apply «branch.node»

theorem «123» (p : Prop) : p → p := by
  exact fun h => h

theorem «a.b».«c d» (p : Prop) (h : p) : p := by
  replace h := «123» p h
  exact h

theorem parallel (p q : Prop) (h : p) (g : q) : q ∧ p := by
  constructor
  rotate_left
  any_goals assumption

theorem invert (x y : Nat) (e : some x = some y) : x = y := by
  injection e

theorem rewriteChain (x y z : Nat) (h₁ : x = y) (h₂ : z = y) : x = z := by
  rewrite [h₁, h₂]
  rfl

theorem rewriteType (P : Nat → Prop) (x y : Nat) (e : x = y) (h : P y) : P x := by
  rwa [e]

theorem cast (x y : Nat) (h : x = y) : (x : Int) = y := by
  exact_mod_cast h

theorem guard (n : Nat) : (n + 2) - 1 = n.succ := by
  set_option maxHeartbeats 100000 in
    omega

theorem lifted (p q : Prop) (a : p) (f : p → q) : q := by
  have k := f a
  clear f a
  exact k

theorem localInstance : (letI : Inhabited Nat := ⟨5⟩; default : Nat) = 5 := by
  letI : Inhabited Nat := ⟨5⟩
  rfl

theorem casts (p : Prop) (h : p) : (haveI : Nonempty p := ⟨h⟩; Classical.choice (α := p) inferInstance) = h := by
  haveI : Nonempty p := ⟨h⟩
  rfl

theorem natAC (a b c : Nat) : a + (b + c) = c + (a + b) := by
  ac_rfl

theorem natAlias (n : Nat) : n = n :=
  suffices n = n from this
  rfl

theorem charCode : 'A'.toNat = 65 := by decide
theorem constructed : s!"{2}" = "2" := by decide
theorem boolIf : (bif (false ^^ true) then true else false) = (2 != 3) := by decide
theorem range : (2 <= 3 ∧ 3 >= 2) ∧ (3 ∣ 6) := by
  exact ⟨⟨by decide, by decide⟩, 2, rfl⟩
theorem shift : ((~~~(1 : UInt8)) &&& 1) = 0 := by decide
theorem vector : (7#5 + 1#5) = 8#5 := by decide
theorem pipelineSome : (some 1 <&> Nat.succ) = (some Nat.succ <*> some 1) := rfl
theorem seqLeft : (some 1 <* some 2) = (some 2 *> some 1) := rfl
theorem bindRev : (some =<< some 2) = ((some >=> some) 2) := rfl
theorem bindComp : ((some <=< some) 3) = some 3 := rfl
theorem ifOption (x : Nat) : (if let some n := some x then n else 0) = x := rfl
theorem viaDo (x : Nat) : (do let n ← some x; return n : Option Nat) = some x := rfl

end

theorem memberLeft (xs : List Nat) (p : Nat → Prop)
    (h : ∀ n ∈ xs, p n ∧ True) : ∀ n ∈ xs, p n := by
  intro n hn
  rcases h n hn with ⟨a, _⟩
  exact a

end Golden
