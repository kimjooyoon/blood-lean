import Lean.Elab.Tactic.Basic
import Lean.Elab.Command
import Std.Tactic.Do
import Std.Internal.Do
import Std.Tactic.BVDecide
import Lean.Elab.Tactic.Try
import Lean.LibrarySuggestions.Basic
import Lean.Meta.Tactic.Cbv.CbvSimproc
import Lean.Meta.Tactic.Simp.Simproc
import Lean.ErrorExplanation

namespace Surface

theorem arithmetic : (binop% Nat.add (nat_lit 1) 2) = unop% Nat.succ 2 := rfl
theorem binary : (binrel% Eq (leftact% Nat.add 2 3) (rightact% Nat.add 3 2)) := rfl
theorem relation : (binrel_no_prop% Eq true True) := rfl
theorem alternative : (binop_lazy% OrElse.orElse (some 1) (some 2)) = some 1 := rfl

theorem typed (x : Nat) : (ensure_type_of% x "nat" (no_implicit_lambda% x)) = x :=
  ensure_expected_type% "equality" rfl

theorem scopedValue (x : Nat) : x = x :=
  let y : type_of% x := x
  let z := value_of% y
  clear% y; show z = x from (wait_for_expected_type% rfl)

theorem mvars (x : Nat) : x = x :=
  let_mvar% ?k := x; wait_if_type_mvar% ?k; wait_if_type_contains_mvar% ?k;
  wait_if_contains_mvar% ?k; show ?k = x from rfl

theorem localOption : (set_option pp.all false in (1 : Nat)) = 1 :=
  with_decl_name% ?localOptionBody (no_error_if_unused% rfl)

theorem inhabits : (@default Nat (inferInstanceAs (Inhabited Nat))) = (default_or_ofNonempty% : Nat) := rfl
theorem plain : (without_expected_type (2 : Nat)) = 2 := (show_term rfl)
theorem lambda : (fun (x : @& Nat) => x) 3 = 3 := by? rfl
theorem asciiExists : exists n : Nat, n = 2 := ⟨2, rfl⟩
theorem asciiIff (p : Prop) : p <-> p := Iff.rfl
def wrapOption {α : Type} (x : Option α) : Option α := x
theorem handoff : (do
    let mut n := 2
    wrapOption (do← n := n + 1)
    return n : Option Nat) = some 3 := rfl

theorem choice : (∃ a : Nat, a = 1) ↔ (Exists fun a : Nat => a = 1) := Iff.rfl

theorem loops : (Id.run do
    let mut n := 0
    for i in [0,1,2] do n := n + i
    unless n > 0 do return 0
    return n) = 3 := by decide

theorem ranges : (([1:7:2]).start, ([2:4]).stop, ([:8:3]).step) = (1, 4, 3) := rfl
theorem slices : (#[1,2,3][:2].size, #[1,2,3][1:].size, #[1,2,3][1:2].size) = (2,2,1) := by decide

theorem suggestions (p : Prop) (hp : p) : p := by
  rename p => h
  expose_names
  trace_state
  trace "p"
  skip
  guard_expr h =ₛ h
  exact?

theorem helper (p q : Prop) (f : p → q) (a : p) : q := by
  as_aux_lemma => apply_rules [f, a]

theorem lets (n : Nat) : (let t := n; t) = n := by
  extract_lets t
  have h : t = n := rfl
  clear_value t
  exact h

theorem lift (n : Nat) : Nat.succ (let t := n; t) = n.succ := by
  lift_lets
  let_to_have
  rfl

theorem order (p q : Prop) (a : p) (b : q) : p ∧ q := by
  refine_lift And.intro ?_ ?_
  rotate_right
  all_goals assumption

theorem iterate (n : Nat) : n = n := by
  let' k := n
  change k = n
  iterate 2 skip
  unhygienic eq_refl

theorem repeated : True → True → True := by
  repeat1' intro
  with_implicit exact True.intro

theorem lifted (n : Nat) : n = n := by refine_lift' rfl
theorem tacticSeq (x : Nat) : x = x := by solve | eq_refl
theorem equality (a b : Nat) (h : a = b) : b = a := by symm_saturate; assumption
theorem algebra (a b : Nat) : a + b = b + a := by ac_nf
theorem normalized (a b : Nat) : a + b = b + a := by ac_nf0; rfl
theorem infer (p : Prop) (h : p) : p := by apply?
theorem shown : 0 = 0 := by show_term eq_refl
theorem conversion (x : Nat) : x + 0 = x := by conv' => rw [Nat.add_zero]; rfl
theorem cbv : 1 + 2 = 3 := by decide_cbv
theorem integral (x y : Nat) (h : x = y) : (x : Int) = (y : Int) := by assumption_mod_cast
theorem addCast (x y : Nat) (h : x = y) : (x : Int) = (y : Int) := by norm_cast0; exact h

theorem traceSimp (a : Nat) : a + 0 = a := by simp?
theorem traceAll (a : Nat) (h : a = 3) : a + 0 = 3 := by simp_all?
theorem delta (a : Nat) : (fun b => b) a = a := by dsimp?
theorem traceBang (a : Nat) : a + 0 = a := by simp?!
theorem traceAllBang (a : Nat) (h : a = 3) : a + 0 = 3 := by simp_all?!
theorem deltaBang (a : Nat) : (fun b => b) a = a := by dsimp?!
theorem deltaAuto (a : Nat) : (fun b => b) a = a := by dsimp!
theorem traceAllAuto (a : Nat) (h : a = 3) : a + 0 = 3 := by simp_all!
theorem traceSimpa (x : Nat) (h : x = 1) : x + 0 = 1 := by simpa? using h
theorem traceSimpaBang (x : Nat) (h : x = 1) : x + 0 = 1 := by simpa?! using h
theorem simpaBang (x : Nat) (h : x = 1) : x + 0 = 1 := by simpa! using h

theorem linarith (x y : Nat) (h : x ≤ y) : x + 2 ≤ y + 2 := by lia

theorem ord (x y z : Nat) (a : x ≤ y) (b : y ≤ z) : x ≤ z := by grind_order
theorem linear (x y : Int) (a : x ≤ y) : x + 1 ≤ y + 1 := by grind_linarith
theorem ring (x : Int) : (x + 1)^2 = x*x + 2*x + 1 := by grobner

theorem arrayGet (xs : Array Nat) (i : Nat) (h : i < xs.size) : sizeOf xs[i] < sizeOf xs + 1 := by array_get_dec
theorem arrayMem (a : Nat) (xs : Array Nat) (h : a ∈ xs) : sizeOf a < sizeOf xs := by array_mem_dec
theorem listMem (a : Nat) (xs : List Nat) (h : a ∈ xs) : sizeOf a < sizeOf xs := by sizeOf_list_dec
inductive Color where
  | red | blue
  deriving BEq

theorem colorRefl : ∀ c : Color, (c == c) = true := by deriving_ReflEq_tactic
theorem colorLaw : ∀ a b : Color, (a == b) = true → a = b := by deriving_LawfulEq_tactic
theorem colorRed : ((Color.red == .red) = true) → Color.red = .red := by deriving_LawfulEq_tactic_step
theorem symbolic (a : Prop) : a → a := by sym => intro h; finish
theorem braces (n : Nat) : n = n := by skip; { rfl }
theorem debugT (n : Nat) : n = n := by dbg_trace "n"; rfl
theorem optionFor : (for _x in [1,2] do pure () : Option Unit) = some () := rfl
theorem optionUnless : (unless False do pure () : Option Unit) = some () := rfl
theorem optionTry : (try throw 1 catch _ => pure 2 : Except Nat Nat) = .ok 2 := rfl

structure AddOne where n : Nat
instance : CoeFun AddOne (fun _ => Nat → Nat) := ⟨fun a x => a.n + x⟩
theorem funCoercion (a : AddOne) : (⇑a) 0 = a.n := rfl
structure Family where elem : Type
instance : CoeSort Family Type := ⟨Family.elem⟩
theorem sortCoercion (f : Family) : ↥f = f.elem := rfl
theorem getElem : 0 < 1 := by get_elem_tactic
theorem getElemExt : 0 < 1 := by get_elem_tactic_extensible
theorem recursion : 0 < 1 := by decreasing_trivial
theorem decreased : 0 < 1 := by decreasing_tactic
theorem decreasing : 0 < 1 := by decreasing_with decide
theorem inductionSize : 1 + 1 = 2 := by clean_wf
theorem equalMap (f : Nat → Nat) : f = f := by apply_ext_theorem; intro; rfl
theorem traceGrind (n : Nat) : n = n := by grind?
theorem traceRw (n : Nat) (h : n = 1) : 1 = n := by rw?
theorem waitTick (n : Nat) : n = n := by sleep 0; rfl
theorem unreachableBranch : (if true then 5 else (unreachable! : Nat)) = 5 := rfl
theorem panicBranch : (if false then (panic! "bad" : Nat) else 7) = 7 := rfl
theorem sref : (StateRefT Nat IO Unit) = (StateRefT Nat IO Unit) := rfl

theorem subsets {α : Type} [HasSSubset α] (x y : α) : (x ⊂ y) ↔ (y ⊃ x) := Iff.rfl
theorem contains {α : Type} [HasSubset α] (x y : α) : (x ⊇ y) ↔ (y ⊆ x) := Iff.rfl
theorem listTree : %[1, 2 | [3]] = [1,2,3] := rfl
theorem rangeStop : ([:4]).stop = 4 := rfl
theorem omitted : (fun (x : Nat) => x) 1 = 1 := exact?%

#guard (1 + 1 == 2)
#guard_expr 1 + 2 = 3
#check Nat.succ
#check_failure ((1 : Nat) : Bool)
#check_tactic 1 + 0 = 1 ~> True by simp
#check_tactic_failure False by rfl
#check_simp (3 : Nat) + 0 ~> 3
#check_simp (fun a : Nat => a) !~>
#synth Decidable True
#reduce (1 + 2 : Nat)
#print Surface.arithmetic
#print sig Surface.arithmetic
#eval (2 + 3 : Nat)
#eval! (2 + 3 : Nat)

theorem deferred (x : Nat) : (let_delayed y := x; let_tmp z := y; z) = x := rfl
theorem delegated (x : Nat) : (private_decl% x) = x := rfl
theorem names : (decl_name% : Lean.Name) = `Surface.names := rfl
theorem quotation : (``Nat.add : Lean.Name) = `Nat.add := rfl
theorem priorities : (eval_prec max) = max_prec ∧ (eval_prio default) = 1000 := ⟨rfl, rfl⟩
theorem pairType : (Σ' _n : Nat, True) = PSigma (fun _ : Nat => True) := rfl
theorem sumType : (Nat ⊕' True) = PSum Nat True := rfl

theorem bools : ((some true <&&> some false) <||> some true) = some true := rfl
local instance : AndThen Nat := ⟨fun x k => x + k ()⟩
theorem seq : ((2 : Nat) >> (3 : Nat)) = 5 := rfl
theorem byTerm (n : Nat) : n = n := by
  run_tac pure ()
  exact rfl
theorem reflect : True := by_elab return Lean.mkConst ``True.intro
theorem castQ (n : Nat) : (n : Int) = n := by apply_mod_cast rfl

theorem flow (x : Nat) : (assert! true; debug_assert! true; x) = x := rfl
theorem patterned : (match some 2 with | y@(some _) => y | none => none) = some 2 := rfl
inductive Ix : Nat → Type where
  | mk (n : Nat) : Ix n
def takeIx : (n : Nat) → Ix n → Nat
  | .(n), .mk n => n
theorem eqPat (n : Nat) : takeIx n (.mk n) = n := rfl
theorem charLit : (('A', "str"), (1.0 : Float)) = (('A', "str"), (1.0 : Float)) := rfl

theorem synth (x : Nat) : x = x := by try? => rfl
theorem suggest (x : Nat) : x = x := by try?
theorem square : True := ∎
theorem qed : True := by ∎
theorem traceBangUsing (x : Nat) (h : x = 1) : x + 0 = 1 := by simpa?! using! h
theorem traceUsing (x : Nat) (h : x = 1) : x + 0 = 1 := by simpa? using! h
theorem bangUsing (x : Nat) (h : x = 1) : x + 0 = 1 := by simpa! using! h
theorem showQuestion (n : Nat) : n = n := show_term_elab rfl
theorem openFor : Id.run (for_in% [1, 2] 0 (fun n k => pure (.yield (k+n)))) = 3 := rfl
theorem openForProof : Id.run (for_in'% [1, 2] 0 (fun n _ k => pure (.yield (k+n)))) = 3 := rfl

#discr_tree_key Nat.succ
#discr_tree_simp_key Nat.add_zero
#check (f!"test")
#check (println! "x")
#check (dbg_trace "x"; 3)
#check (idbg 2; pure 3 : IO Nat)
#check (Macro.trace[surface] "x")
def handle (x : Nat) := x
attribute [simp] handle
seal handle
unseal handle
theorem defUnsealed : handle 3 = 3 := rfl
#print equations Surface.handle
#with_exporting #check Surface.handle

namespace Nested
def value := 4
end Nested
export Nested (value)
theorem exposed : value = 4 := rfl
with_weak_namespace Nested #check value

structure Wrap where val : Nat
deriving instance DecidableEq for Wrap
theorem wrap : Wrap.mk 2 ≠ Wrap.mk 3 := by decide
class abbrev Shape (α : Type) := Inhabited α
#where
#version
#show_deprecated_modules
#import_path Nat.add
assert_not_exists Surface.future
def future := 5
#check_assertions
#guard (include_str "../lean-toolchain").startsWith "leanprover/lean4:"
register_tactic_tag blood "blood"
register_sym_simp surfaceS where pre := ground
register_sym_dsimp surfaceD where pre := beta
assert_not_imported Nonexistent.Surface

declare_syntax_cat surfaceAtom
syntax "val%" : surfaceAtom
macro "boxed%" "val%" : term => `(4)
theorem boxed : boxed% val% = 4 := rfl
binder_predicate x " beyond% " y:term => `($x > $y)
theorem pred : ∃ n beyond% (1 : Nat), n = 2 := ⟨2, by decide, rfl⟩

syntax digitPair := num " **% " num
elab "triple%" : term => return Lean.mkNatLit 3
theorem elaborated : triple% = 3 := rfl
syntax "unit5%" : term
elab_rules : term
  | `(unit5%) => return Lean.mkNatLit 5
theorem extraRules : unit5% = 5 := rfl

declare_simp_like_tactic dropZero "drop_zero " (autoUnfold := true)
theorem drop : 3 + 0 = 3 := by drop_zero
initialize token : Nat ← pure 9
run_cmd do
  let xs := #[
    (← `(rcasesPat| ⟨x, y⟩)).raw, (← `(rcasesPat| _)).raw, (← `(rintroPat| _)).raw,
    (← `(conv| lhs)).raw, (← `(grind| skip)).raw,
    (← `(binderPred| > 0)).raw, (← `(grind_ref| h)).raw,
    (← `(sym_simproc| ground)).raw, (← `(sym_dsimproc| beta)).raw,
    (← `(sym_simp_field| maxSteps := 2)).raw,
    (← `(sym_dsimp_field| maxSteps := 2)).raw,
    (← `(sym_discharger| grind)).raw,
    (← `(#check True)).raw, (← ``(True)).raw,
    (← `(command| #check True)).raw, (← `(tactic| rfl)).raw,
    (← `(tactic| skip; rfl)).raw ]
  for x in xs do
    if x.isMissing then throwError "syntax"
run_meta do
  let e := Lean.mkApp (Lean.mkConst ``Nat.succ) (Lean.mkNatLit 0)
  let k ← (let_expr Nat.succ v := e | throwError "succ"; pure v)
  let k' ← (match_expr e with
    | Nat.succ v => pure v
    | _ => throwError "nat")
  unless k == k' do throwError "test"
  match_expr e with
  | Nat.succ n => unless n == k do throwError "nat"
  | _ => throwError "match"
run_elab pure ()
theorem bvNeutral (n : BitVec 8) : n + 0 = n := by bv_normalize
theorem bvOr (n : BitVec 6) : n ||| n = n := by bv_decide
theorem bvHint (n : BitVec 5) : n &&& n = n := by bv_decide?

section
open Std.Do

theorem project (P Q : SPred [Nat]) : Q ∧ P ⊢ₛ P ∧ Q := by
  mstart
  mintro h
  mcases h with ⟨q, p⟩
  mrefine ⟨p, q⟩

theorem retain (P Q : SPred [Nat]) : P ⊢ₛ Q → (P ∨ Q) ∧ (Q ∨ P) := by
  mintro _ h
  mclear h
  mrename_i p
  mconstructor
  · mleft; massumption
  · mright; mexact p

theorem rotate (P Q : SPred [Nat]) : Q ⊢ₛ P → P ∧ Q := by
  mintro q p
  mrevert p
  mintro h
  mrefine ⟨h, q⟩

theorem retainState (P : SPred [Nat]) (x y : Nat) : ⌜x = y⌝ ∧ P ⊢ₛ P := by
  mintro hp
  mframe
  massumption

theorem transform (P Q : SPred [Nat]) : (Q → P) ⊢ₛ Q → P ∧ Q := by
  mintro f q
  mhave p : P := by mspecialize f q; mexact f
  mreplace f : Q := by mexact q
  mrefine ⟨p, f⟩

theorem useRule (P Q : SPred [Nat]) (f : ⊢ₛ Q → P) : Q ⊢ₛ P ∨ Q := by
  mintro q
  mspecialize_pure f q => p
  mleft
  mexact p

theorem witness (ψ : Nat → SPred [Nat]) (n : Nat) : ψ (n + n) ⊢ₛ ∃ x, ψ (x + x) := by
  mintro h
  mexists n

theorem absurdPred (P : SPred [Nat]) : ⌜False⌝ ⊢ₛ P ∧ P := by
  mintro h
  mexfalso
  mexact h

theorem purePred (n k : Nat) : (⌜n = k⌝ : SPred [Nat]) ⊢ₛ ⌜k = n⌝ := by
  mintro h
  mpure h
  mpure_intro
  exact h.symm

theorem stopPred (n : Nat) : (⌜n = 0⌝ : SPred []) ⊢ₛ ⌜0 = n⌝ := by
  mstart
  mstop
  mleave
  intro h
  exact h.symm

theorem stepSpec (x : Nat) :
    ⦃⌜True⌝⦄ (pure (x + 2) : Id Nat) ⦃⇓ r => ⌜r = x + 2⌝⦄ := by
  mintro _
  mspec
  all_goals grind

set_option mvcgen.warning false in
theorem stepVC (n : Nat) :
    ⦃fun k => ⌜k = n⌝⦄ (get : StateM Nat Nat) ⦃⇓ r k => ⌜r = n ∧ k = r⌝⦄ := by
  mvcgen
  all_goals grind

end

section
open Std.Internal.Do
set_option mvcgen.warning false in
theorem stepVC2 (n : Nat) :
    ⦃fun k => k = n⦄ (set (n + 2) : StateM Nat Unit) ⦃fun _ k => k = n + 2⦄ := by
  vcgen with finish

end

section
open Lean Meta

theorem defaultFromFields : (struct_inst_default% : Wrap).val = 0 := rfl

elab "asEight%" e:term : term =>
  Elab.Term.elabToSyntax (fun _ => pure (mkNatLit 8)) fun _ => Elab.Term.elabTerm e none
theorem fixedElaborator : asEight% (elabToSyntax% 0) = (8 : Nat) := rfl

set_option genInjectivity false in
inductive Boxed where
  | atPos (n : Nat)
gen_injective_theorems% Boxed
theorem boxedPosition (n k : Nat) (h : Boxed.atPos n = Boxed.atPos k) : n = k :=
  Boxed.atPos.inj h

theorem tokens (x : Nat) : (x, 42, "abc", 'A', (1.0 : Float)) = (x, 42, "abc", 'A', (1.0 : Float)) := by { rfl }
theorem orderLE (x y : Nat) : x <= y ↔ x ≤ y := Iff.rfl
theorem orderGE (x y : Nat) : x >= y ↔ y ≤ x := Iff.rfl
theorem holds (x : Nat) : (satisfies_binder_pred% x > 0) ↔ 0 < x := Iff.rfl

def marker (x : Nat) := x
theorem markerId (x : Nat) : marker x = x := rfl
grind_pattern markerId => marker x
#grind_lint inspect markerId
#grind_lint check in Surface
#grind_lint mute markerId
#grind_lint skip markerId
grind_annotated "2026-01-01"
recommended_spelling "marker" for "tag%" in [marker]
simproc simplifyMark (marker _) := fun e => do
  let x := e.appArg!
  return .done { expr := x, proof? := some (mkApp (mkConst ``markerId) x) }
dsimproc reduceMark (marker _) := fun e => return .done e.appArg!
cbv_simproc evalMark (marker _) := fun _ => return .rfl
simproc_decl onMark (marker _) := fun _ => return .continue
dsimproc_decl onMarkD (marker _) := fun _ => return .continue
cbv_simproc_decl onMarkC (marker _) := fun _ => return .rfl

builtin_simproc builtinMark (marker _) := fun _ => return .continue
builtin_dsimproc builtinMarkD (marker _) := fun _ => return .continue
builtin_cbv_simproc builtinMarkC (marker _) := fun _ => return .rfl
builtin_simproc_decl baseMark (marker _) := fun _ => return .continue
builtin_dsimproc_decl baseMarkD (marker _) := fun _ => return .continue
builtin_cbv_simproc_decl baseMarkC (marker _) := fun _ => return .rfl

meta def matchMark : Simp.Simproc := fun _ => return .continue
simproc_pattern% marker _ => matchMark
def matchBase : Simp.Simproc := fun _ => return .continue
builtin_simproc_pattern% marker _ => matchBase
meta def matchMarkC : Sym.Simp.Simproc := fun _ => return .rfl
cbv_simproc_pattern% marker _ => matchMarkC
def matchBaseC : Sym.Simp.Simproc := fun _ => return .rfl
builtin_cbv_simproc_pattern% marker _ => matchBaseC

run_meta do
  for p in [``simplifyMark, ``reduceMark, ``evalMark, ``onMark, ``onMarkD, ``onMarkC,
      ``builtinMark, ``builtinMarkD, ``builtinMarkC, ``baseMark, ``baseMarkD, ``baseMarkC,
      ``matchMark, ``matchMarkC, ``matchBase, ``matchBaseC] do
    unless (← getEnv).contains p do throwError "procedure"

theorem simplifyRun (n : Nat) : marker n = n := by simp only [simplifyMark]
theorem simplifyD (n : Nat) : marker n = n := by dsimp only [reduceMark]
theorem evalRun : marker 4 = 4 := by cbv

unif_hint (n : Nat) where
  ⊢ marker n ≟ n
theorem markerNe (x y : Nat) : (marker x ≠ marker y) ↔ x ≠ y := Iff.rfl
norm_cast_add_elim markerNe

syntax (name := oldMark) "oldMark%" : term
deprecated_syntax oldMark (since := "2026-01-01")
/-- -/
add_decl_doc marker
docs_to_verso marker
/-- -/
tactic_extension Lean.Parser.Tactic.intro
#print tactic tags

def hd : Lean.Parser.Parser := leading_parser "tag%"
def tl := trailing_parser:70 "tail%"
unsafe def unbox : Nat := unsafe 3

set_library_suggestions fun _ _ => pure #[{ name := ``markerId, score := 1.0 }]
theorem suggestMark (n : Nat) : marker n = n := by suggestions; rfl
register_try?_tactic rfl
/-- -/
register_error_explanation surface.probe { summary := "probe", sinceVersion := "4.34.1" }
run_cmd do
  let old ← get
  let ref ← getRef
  logNamedWarning surface.probe "w"
  logNamedWarningAt ref surface.probe "w2"
  logNamedError surface.probe "e"
  logNamedErrorAt ref surface.probe "e2"
  try throwNamedError surface.probe "a" catch e => logError e.toMessageData
  try throwNamedErrorAt ref surface.probe "b" catch e => logError e.toMessageData
  let fresh := (← get).messages.toList.drop old.messages.toList.length
  let logged ← fresh.mapM fun m => m.data.toString
  set old
  unless logged == ["w", "w2", "e", "e2", "a", "b"] do throwError "log {logged}"

run_cmd do
  let x := mkIdent `sample
  let raw ← `(rawStx| $x)
  let filter ← `(grind_filter| h)
  if raw.raw.isMissing || filter.raw.isMissing then throwError "quotation"

builtin_grind_propagator markUp ↑marker := fun _ => pure ()
unlock_limits in
run_cmd do
  unless Lean.maxHeartbeats.get (← getOptions) == 0 do throwError "limits"
#time #guard (marker 2 == 2)
#info_trees in #check marker
deprecated_module (since := "2026-01-01")
reset_grind_attrs%
run_meta do
  if ← Lean.Meta.Grind.grindExt.isEMatchTheorem ``markerId then throwError "grind reset"
end

namespace Unsigned
open Std (LawfulOrderLT IsLinearOrder)
open UInt8
attribute [-simp] _root_.UInt8.not_le
abbrev UInt8.toFin := _root_.UInt8.toFin
declare_bitwise_uint_theorems UInt8 8
declare_uint_theorems UInt8 8
end Unsigned

namespace Signed
open Int8
declare_int_theorems Int8 8
declare_bitwise_int_theorems Int8 8
end Signed

theorem unsignedSum (x y : UInt8) : (x + y).toBitVec = x.toBitVec + y.toBitVec :=
  Unsigned.UInt8.toBitVec_add
theorem unsignedBits (x y : UInt8) : (x &&& y).toBitVec = x.toBitVec &&& y.toBitVec :=
  Unsigned.UInt8.toBitVec_and x y
theorem signedSum (x y : Int8) : (x + y).toBitVec = x.toBitVec + y.toBitVec :=
  Signed.Int8.toBitVec_add
theorem signedBits (x y : Int8) : (x ^^^ y).toBitVec = x.toBitVec ^^^ y.toBitVec :=
  Signed.Int8.toBitVec_xor x y

set_option warningAsError false in
theorem legacyStep (n : Nat) : n < n+1 := by cutsat
set_option warningAsError false in
theorem legacyBind (p : Prop) (hp : p) : p := let_fun h := hp; h
set_option warningAsError false in
theorem omittedType (n : Nat) : @Eq ⋯ n n := rfl

end Surface
