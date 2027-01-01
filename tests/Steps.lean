import Lean.Elab.Command
import Lean.Server.CodeActions.Attr
import Lean.Meta.Tactic.Cbv.CbvSimproc
import Lean.Meta.Tactic.Simp.Simproc
import Lean.Meta.Basic
import Lean.Meta.Tactic.Grind.PropagatorAttr
import Std.Internal.Do
import Std.Tactic.BVDecide

namespace Steps

theorem converted (x : Nat) (h : x = 1) : (x + 0) + x = 2 := by
  conv =>
    guard_hyp h : x = 1
    guard_expr x =ₛ x
    guard_target = (x + 0) + x = 2
    enter [1, 1]
    rewrite [Nat.add_zero]
  conv => left; args <;> erw [h]

theorem control (x : Nat) : (x + 0) + 0 = x := by
  conv =>
    lhs
    fail_if_success rw [Nat.mul_one]
    (try rw [Nat.add_zero])
    repeat rw [Nat.add_zero]
    trace_state

theorem directed (x : Nat) : x = 0 + x := by
  conv =>
    right
    { skip; first | rw [Nat.zero_add] | rfl }

theorem simplify (x : Nat) : x + 0 = 0 + x := by
  conv =>
    congr
    · simp [Nat.add_zero]
    · simp? [Nat.zero_add]

theorem pair (x : Nat) : x + 0 = x + 0 := by
  conv =>
    congr
    all_goals { dsimp [Nat.add_zero] }

theorem bind : (fun n : Nat => n + 0) = id := by
  conv =>
    lhs
    ext n
    rw [Nat.add_zero]
  conv =>
    rhs
    unfold id

theorem anonymous : (fun n : Nat => n) = id := by
  conv =>
    lhs
    intro n
    rfl
    done
  rfl

def box (n : Nat) := n + 1

theorem functions (x : Nat) : box x = Nat.succ x := by
  conv =>
    lhs
    fun
    delta box

theorem redex (x : Nat) : (fun n => n + 0) x = x := by
  conv =>
    lhs
    whnf

theorem closed : (2 : Nat) + 3 = 5 := by
  conv => lhs; cbv

theorem numeric : (6 : Nat) = 2 + 4 := by
  conv => rhs; reduce

theorem viaWord (x : Nat) : (0 + x, x + 0) = (x, x) := by
  conv =>
    pattern (0 + x)
    conv => rw [Nat.zero_add]
  conv =>
    lhs
    arg 2
    change x

theorem lifted (x : Nat) : (let a := x; a + 0) = x := by
  conv =>
    lhs
    let_to_have
    zeta
  rfl

theorem lets (x : Nat) : (let y := x; y) + 0 = x := by
  conv =>
    lhs
    lift_lets
    extract_lets a
    dsimp?

theorem split (x : Nat) : 0 + x = 0 + x := by
  conv =>
    congr
    case a => focus rw [Nat.zero_add]
    case' a => rw [Nat.zero_add]

theorem sibling (x : Nat) : 0 + x = x := by
  conv =>
    congr
    any_goals rw [Nat.zero_add]
    next => rfl

theorem tacticStep (x _y : Nat) : 0 + x = x := by
  conv =>
    clear _y
    tactic' => skip
    lhs
    tactic => exact Nat.zero_add x

theorem applyStep (x : Nat) : 0 + x = x := by
  conv => lhs; apply Nat.zero_add

theorem fastCast (x : Nat) : ((x + 1 : Nat) : Int) = (x : Int) + 1 := by
  conv => lhs; norm_cast
  exact Int.natCast_add x 1

theorem patternMatch : (match true with | true => 1 | false => 0) = 1 := by
  conv => lhs; simp_match

theorem steps (x : Nat) : 0 + x = x := by
  conv =>
    lhs
    calc 0 + x = x := Nat.zero_add x

theorem inspect (a b : Nat) (_u : a = b) (p : Nat → Prop) (_f : ∀ x, p x) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    show_asserted
    show_true
    show_false
    show_eqcs
    show_cases
    show_state
    show_local_thms
    show_goals
    finish?

theorem filters (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    show_asserted !(gen < 1 && gen = 2) && gen != 3
    show_state gen ≤ 4 && gen <= 5 || gen > 6 || gen ≥ 7 && gen >= 8 && a
    cases?
    skip <;> cases_next

theorem splitOr (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    case grind => cases #ff42
    done

theorem controlG (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    fail_if_success fail
    try (skip)
    repeat fail
    first (fail) (show_term finish)

theorem tacticsG (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    set_option pp.all false in
      set_config (splits := 4) in
        any_goals focus finish

theorem symmetry (p q : Prop) : p ∧ q → q ∧ p := by
  sym =>
    intro~ h
    internalize
    apply And.intro
    next => exact h.2
    next => tactic => exact h.1

theorem symOr (p q : Prop) : p ∧ q → q ∧ p := by
  sym =>
    intros~
    rename_i h
    expose_names
    internalize_all
    apply And.intro
    next => exact h.2
    · exact h.1

theorem symAdd (x : Nat) : x + 0 = x := by
  sym =>
    rw [Nat.add_zero]

theorem symSimp (x : Nat) : 0 + x = x := by
  sym =>
    simp [Nat.zero_add]

theorem symDSimp (x : Nat) : (x, 1).1 = x := by
  sym =>
    dsimp
    tactic => rfl

theorem symEval : 1 + 2 = 3 := by
  sym => cbv

theorem symLogic (p : Prop) : p → p := by
  sym =>
    intros
    by_contra
    done

theorem facts (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    have hp : a = 0 ∨ a = 1 := h
    have hi : a ≤ 1
    finish

theorem instantiateG (p : Nat → Prop) (h : ∀ n, p n) : p 0 := by
  sym =>
    by_contra
    instantiate
    done

theorem inequalities (x y : Int) (h : x ≤ y) : x+2 ≤ y+3 := by
  sym => lia

theorem linearG (x y : Int) (h : x ≤ y) : x+4 ≤ y+5 := by
  sym => linarith

theorem swaps (x y : Nat) : x + y = y + x := by
  sym => ac

theorem polynomial (x y : Int) : (x+y)*(x+y) = x*x + 2*x*y + y*y := by
  sym => ring

theorem bridge (x : Int) (f : Int → Nat) (a : 0 ≤ x) (b : x ≤ 1) : f x = f 0 ∨ f x = f 1 := by
  grind =>
    mbtc
    finish

theorem ordinal (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    cases #ff42/1
    done

theorem splitG (a : Nat) (h : a = 0 ∨ a = 1) : a*a = a := by
  grind =>
    all_goals finish

theorem bits (x : BitVec 8) : x &&& 0 = 0 := by
  grind => bv_normalize

theorem normalize (x : BitVec 5) : x ^^^ x = 0 := by
  grind => bv_decide?

theorem complement (x : BitVec 8) : x ^^^ x = 0 := by
  grind => bv_decide

universe u v

theorem levels (_A : Sort u) (_B : Sort v) (X : Sort (imax (u+1) v)) (Y : Sort (max u v)) (x : X) (y : Y) :
    @id.{_} X x = x ∧ @id.{max u v} Y y = y := ⟨rfl, rfl⟩

theorem typedLevels (X : Sort u) (x : X) : @id.{u} X x = x ∧ @id.{0} True True.intro = True.intro := ⟨rfl,rfl⟩

theorem excluded (s : List Nat) : ∀ x ∉ s, x ∉ s := by
  intro x h
  exact h

theorem subsets (s : List Nat) : (∀ t ⊆ s, t ⊆ s) ∧ (∀ t ⊇ s, t ⊇ s) := by
  exact ⟨fun _ h => h, fun _ h => h⟩

theorem strictSubsets {α : Type} [HasSSubset α] (s : α) : (∀ t ⊂ s, t ⊂ s) ∧ (∀ t ⊃ s, t ⊃ s) := by
  exact ⟨fun _ h => h, fun _ h => h⟩

theorem patterns : (∀ x : Nat, x = x) ∧ (True ∧ True → True) := by
  constructor
  · rintro (x : Nat)
    exact rfl
  · intro p
    rcases p with @⟨h, -⟩
    exact h

structure Values where
  read : Nat → Nat

theorem fields : ({ read | 0 => 4 | _ => 1 } : Values).read 0 = 4 := rfl

theorem readBack (n : Nat) : (do
    let some x := some n | return 0
    let mut y := x
    y ← some (y + 1)
    have h := y
    match some h with
      | none => return 0
      | some z => return z : Option Nat) = some (n + 1) := rfl

theorem localLoop : (Id.run do
    let mut acc := 0
    for x in [0,1,2,3] do
      if x == 0 then continue
      if x == 3 then break
      acc := acc + x
    return acc) = 3 := by decide

theorem assertions : (Id.run do
    assert! true
    debug_assert! true
    return 2) = 2 := by decide

run_meta do
  let e := Lean.mkApp (Lean.mkConst ``Nat.succ) (Lean.mkNatLit 2)
  let_expr Nat.succ x := e | throwError "ctor"
  let_expr Nat.succ y ← e | throwError "ctor"
  unless x == y do throwError "operand"

run_cmd do
  let rec loop : Nat → Nat
    | 0 => 3
    | n+1 => loop n
  unless loop 2 == 3 do throwError "rec"
  let mut a := 0
  while a < 2 do a := a + 1
  repeat
    a := a + 2
    if a > 3 then break
  repeat
    a := a + 1
  until a == 5
  unless a == 5 do throwError "loop"

syntax:(min + 21 - 1) (priority := mid + 2 - 1) "mixSteps%" term:arg term:lead : term
macro_rules
  | `(mixSteps% $x $y) => `($x + $y)

theorem mixed : (mixSteps% 1 2) = 3 := rfl

syntax:min1 "arraySteps%" "[" term,*,? "]" : term
syntax "manySteps%" "[" term,+,? "]" : term
syntax "otherSteps%" term,* ";" term,+ ";" : term
syntax "tokSteps%" (&"id" <|> "pick")? num+ str* !ident : term
syntax "sepSteps%" sepBy(num, ",") ";" sepBy1(num, ";") : term
syntax "altSteps%" orelse(num, str) : term
syntax "joinSteps%" unicode("∩!", "cap!") withoutPosition(term) : term

register_sym_simp stepSelf where
  pre := self
  maxSteps := 3

register_sym_simp stepS where
  pre := (none >> ground >> control >> telescope) <|> arrow_telescope
  post := rewrite [Nat.zero_add] with (self)
  maxSteps := 80
  maxDischargeDepth := 1

register_sym_simp stepR where
  pre := control
  post := rewrite sym_simp with none >> rewrite [Nat.add_zero] with grind

register_sym_dsimp stepD where
  pre := (none >> beta >> zeta) <|> zeta_delta >> proj >> match
  post := ground
  maxSteps := 80

theorem variantS (x : Nat) : 0 + x = x := by
  sym => simp stepS

theorem variantR (x : Nat) : x + 0 = x := by
  sym => simp stepR; tactic => rfl

theorem variantD (x : Nat) : (x, 0).1 = x := by
  sym =>
    dsimp stepD
    tactic => rfl

@[univ_out_params]
class Value (α : Type u) where
  take : α

@[default_instance]
instance : Value Nat := ⟨4⟩

abbrev flag : Value Bool := ⟨true⟩
attribute [instance] flag

theorem flags : Value.take (α := Nat) = 4 ∧ Value.take (α := Bool) = true := by decide

@[specialize]
def twice (f : Nat → Nat) (a : Nat) := f (f a)

@[deprecated_arg old n (since := "2026-01-01")]
def tick (n : Nat) := n+1

theorem tickResult (x : Nat) : twice tick x = x+2 := rfl

register_tactic_tag stepTag "stepTag"

syntax (name := tickTac) "tick_rfl" : tactic
macro_rules | `(tactic| tick_rfl) => `(tactic| rfl)
attribute [tactic_name "tick_rfl", tactic_tag stepTag] tickTac

syntax (name := tickAlt) "tick_again" : tactic
macro_rules | `(tactic| tick_again) => `(tactic| tick_rfl)
attribute [tactic_alt tickTac] tickAlt

theorem tickProof : tick 3 = 4 := by tick_again

open Lean Meta
def tagged (x : Nat) := x

simproc_decl fixTag (tagged _) := fun _ => return .continue
attribute [simproc] fixTag
simproc_decl fixTag2 (tagged _) := fun _ => return .continue
attribute [sevalproc] fixTag2

cbv_simproc_decl evalTag (tagged _) := fun _ => return .rfl
attribute [cbv_simproc] evalTag

@[grind?] theorem reduceTag (x : Nat) : tagged x = x := rfl
@[grind!?] theorem addTag (x : Nat) : tagged (x+1) = x+1 := rfl

theorem callTag (n : Nat) : tagged n = n := by
  grind only => use [reduceTag]

structure Sample where
  val : Nat

attribute [class] Sample

@[coe] def Sample.toNat (x : Sample) := x.val
instance : Coe Sample Nat := ⟨Sample.toNat⟩

@[export blood_lean_test_add]
def exported (x : Nat) := x + 1

@[extern "blood_lean_test_add"]
def foreign (x : Nat) := x + 1

theorem functionsAgree (x : Sample) : exported x = foreign x := rfl

syntax (name := stamp) "stampSteps%" : term
@[macro stamp] def stampImpl : Lean.Macro := fun _ => `(4)

theorem stampResult : stampSteps% = 4 := rfl

inductive Token where
  | mk

@[recursor 1]
def tokenRec {motive : Token → Sort u} (h : motive .mk) (t : Token) : motive t :=
  match t with | .mk => h

@[lia!]
theorem tickLe (x : Nat) : x ≤ tick x := Nat.le_succ _
@[lia?]
theorem tickGt (x : Nat) : tick x > x := Nat.lt_succ_self _
@[lia!?]
theorem tickEq (x : Nat) : tick x = x+1 := rfl

open Lean Meta
builtin_simproc_decl btag (tagged _) := fun _ => return .continue
attribute [builtin_simproc] btag
builtin_simproc_decl btag2 (tagged _) := fun _ => return .continue
attribute [builtin_sevalproc] btag2
builtin_cbv_simproc_decl btag3 (tagged _) := fun _ => return .rfl
attribute [builtin_cbv_simproc] btag3

@[builtin_grind_propagator ↑ tagged] def visitTag : Lean.Meta.Grind.Propagator := fun _ => pure ()

@[command_code_action]
meta def checkAction : Lean.CodeAction.CommandCodeAction := fun _ _ _ _ => pure #[]
@[builtin_command_code_action]
def checkBuiltin : Lean.CodeAction.CommandCodeAction := fun _ _ _ _ => pure #[]

def debugDo (x : Nat) : IO Nat := do
  dbg_trace "steps"
  idbg (x : Nat)
  return x

set_option experimental.intrinsic true in
def assertDo : Id Nat := do
  assert True
  return 8

end Steps
