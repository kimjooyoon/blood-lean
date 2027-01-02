import Std

namespace Selection

universe u

variable {α : Type u}

def extend (n : Nat) (xs tail : Nat → α) (v : Nat) : α :=
  if v < n then xs v else tail (v - n)

def frame (extra fields ih : Nat) (args ctor hole : Nat → α) : Nat → α :=
  extend ih hole (extend fields (fun v => ctor (fields - 1 - v)) (fun v => args (extra + v)))

def read (extra fields ih inner : Nat) (args ctor : Nat → α) (field : α) (v : Nat) : α :=
  let shift := fields + ih + inner
  if v < inner then field
  else if v ≥ shift then args (extra + v - shift)
  else ctor (shift - 1 - v)

theorem selector (extra fields ih inner v : Nat) (args ctor hole : Nat → α) (field : α)
    (live : v < inner ∨ inner + ih ≤ v) :
    read extra fields ih inner args ctor field v =
      extend inner (fun _ => field) (frame extra fields ih args ctor hole) v := by
  by_cases early : v < inner
  · simp [read, extend, early]
  have safe : ¬ v - inner < ih := by omega
  by_cases outer : v ≥ fields + ih + inner
  · have past : ¬ v - inner - ih < fields := by omega
    have offset : extra + v - (fields + ih + inner) = extra + (v - inner - ih - fields) := by omega
    simp [read, frame, extend, early, outer, safe, past, offset]
  · have inside : v - inner - ih < fields := by omega
    have offset : fields + ih + inner - 1 - v = fields - 1 - (v - inner - ih) := by omega
    simp [read, frame, extend, early, outer, safe, inside, offset]

theorem fieldBinder (k ih nf a : Nat) (xs : Nat → α) (bound : ih + nf ≤ a)
    (scope : a < ih + nf + k) :
    a - (ih + nf) < k ∧ xs (k - 1 - (a - (ih + nf))) = xs (k + nf + ih - 1 - a) := by
  constructor
  · omega
  · congr 1
    omega

inductive Term where
  | var (v : Nat)
  | app (f x : Term)
  | bind (ty body : Term)

def Needs (p : Nat → Prop) : Term → Prop
  | .var v => p v
  | .app f x => Needs p f ∧ Needs p x
  | .bind t body => Needs p t ∧ Needs (fun i => i = 0 ∨ p (i - 1)) body

def push (x : α) (env : Nat → α) : Nat → α
  | 0 => x
  | i + 1 => env i

variable (apply : α → α → α) (binder : α → (α → α) → α)

def eval (env : Nat → α) : Term → α
  | .var v => env v
  | .app f x => apply (eval env f) (eval env x)
  | .bind ty body => binder (eval env ty) (fun x => eval (push x env) body)

theorem support (e : Term) (p : Nat → Prop) (env env' : Nat → α)
    (live : Needs p e) (agree : ∀ i, p i → env i = env' i) :
    eval apply binder env e = eval apply binder env' e := by
  induction e generalizing p env env' with
  | var v => exact agree v live
  | app f x hf hx =>
    simp only [Needs] at live
    simp only [eval, hf p env env' live.1 agree, hx p env env' live.2 agree]
  | bind ty body ht hb =>
    simp only [Needs] at live
    simp only [eval, ht p env env' live.1 agree]
    apply congrArg (binder _)
    funext x
    apply hb _ _ _ live.2
    intro i hi
    cases i with
    | zero => rfl
    | succ j =>
      simp only [Nat.succ_ne_zero, false_or, Nat.add_one_sub_one] at hi
      exact agree j hi

theorem substitute (extra fields ih inner : Nat) (args ctor hole : Nat → α) (field : α)
    (e : Term) (live : Needs (fun v => v < inner ∨ inner + ih ≤ v) e) :
    eval apply binder (read extra fields ih inner args ctor field) e =
      eval apply binder (extend inner (fun _ => field) (frame extra fields ih args ctor hole)) e := by
  apply support apply binder e _ _ _ live
  exact fun v hv => selector extra fields ih inner v args ctor hole field hv

theorem skipUnused (count : Nat) (needed : Nat → Prop) [DecidablePred needed]
    (args outer : Nat → α) (unused : α) (e : Term)
    (live : Needs (fun i => count ≤ i ∨ needed i) e) :
    eval apply binder (extend count (fun i => if needed i then args i else unused) outer) e =
      eval apply binder (extend count args outer) e := by
  apply support apply binder e _ _ _ live
  intro i hi
  by_cases h : i < count
  · have useArg : needed i := hi.resolve_left (by omega)
    simp [extend, h, useArg]
  · simp [extend, h]

theorem symmetric (w₀ w₁ c₀ c₁ : Int) :
    2 * (w₁ * c₁ - w₀ * c₀) =
      (w₁ - w₀) * (c₀ + c₁) + (w₀ + w₁) * (c₁ - c₀) := by
  grind

end Selection
