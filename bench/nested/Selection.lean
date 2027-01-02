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

def Live (inner ih : Nat) : Term → Prop
  | .var v => v < inner ∨ inner + ih ≤ v
  | .app f x => Live inner ih f ∧ Live inner ih x

def eval (apply : α → α → α) (env : Nat → α) : Term → α
  | .var v => env v
  | .app f x => apply (eval apply env f) (eval apply env x)

theorem substitute (extra fields ih inner : Nat) (args ctor hole : Nat → α) (field : α)
    (apply : α → α → α) (e : Term) (live : Live inner ih e) :
    eval apply (read extra fields ih inner args ctor field) e =
      eval apply (extend inner (fun _ => field) (frame extra fields ih args ctor hole)) e := by
  induction e with
  | var v => exact selector _ _ _ _ _ _ _ _ _ live
  | app f x hf hx =>
    change Live inner ih f ∧ Live inner ih x at live
    simp only [eval, hf live.1, hx live.2]

end Selection
