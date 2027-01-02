import Std

namespace Route

universe u

variable {α : Type u}

def frame (count : Nat) (fields outer : Nat → α) (i : Nat) : α :=
  if i < count then fields (count - 1 - i) else outer (i - count)

def cons (value : α) (ctx : Nat → α) (i : Nat) : α :=
  if i = 0 then value else ctx (i - 1)

def lookup (count forwarded : Nat) (fields outer : Nat → α) (i : Nat) : α :=
  if i = 0 then fields (count - forwarded)
  else if i ≥ count + 1 then outer (i - (count + 1))
  else fields (count - i)

theorem projection (count p : Nat) (fields outer : Nat → α)
    (bound : 0 < p ∧ p ≤ count) :
    frame count fields outer (p - 1) = fields (count - p) := by
  have a : p - 1 < count := by omega
  have b : count - 1 - (p - 1) = count - p := by omega
  simp [frame, a, b]

theorem selector (count forwarded : Nat) (fields outer : Nat → α)
    (bound : 0 < forwarded ∧ forwarded ≤ count) :
    cons (frame count fields outer (forwarded - 1)) (frame count fields outer) =
      lookup count forwarded fields outer := by
  funext i
  by_cases zero : i = 0
  · simp [zero, cons, lookup, projection count forwarded fields outer bound]
  by_cases past : i ≥ count + 1
  · have a : ¬i - 1 < count := by omega
    have b : i - 1 - count = i - (count + 1) := by omega
    simp [lookup, cons, frame, zero, past, a, b]
  · have a : i - 1 < count := by omega
    have b : count - 1 - (i - 1) = count - i := by omega
    simp [lookup, cons, frame, zero, past, a, b]

theorem arm (count major forwarded head : Nat) (fields outer : Nat → α)
    (key : α → Nat) (branches : Nat → (Nat → α) → α)
    (majorBound : 0 < major ∧ major ≤ count)
    (argBound : 0 < forwarded ∧ forwarded ≤ count)
    (outside : count + 1 ≤ head) :
    let ctx := frame count fields outer
    let inner := cons (ctx (forwarded - 1)) ctx
    (inner head, branches (key (ctx (major - 1))) inner) =
      (outer (head - (count + 1)),
       branches (key (fields (count - major))) (lookup count forwarded fields outer)) := by
  dsimp only
  rw [selector count forwarded fields outer argBound, projection count major fields outer majorBound]
  have h : head ≠ 0 := by omega
  simp [lookup, h, outside]

inductive Tree (α : Type u) where
  | leaf (result : (Nat → α) → α)
  | split (count major forwarded : Nat)
      (test : 0 < major ∧ major ≤ count)
      (arg : 0 < forwarded ∧ forwarded ≤ count)
      (load : (Nat → α) → Nat → α) (tag : α → Nat) (branch : Nat → Tree α)

def eager : Tree α → (Nat → α) → α
  | .leaf result, outer => result outer
  | .split count major forwarded _ _ load tag branch, outer =>
    let ctx := frame count (load outer) outer
    eager (branch (tag (ctx (major - 1)))) (cons (ctx (forwarded - 1)) ctx)

def direct : Nat → Tree α → (Nat → α) → α
  | 0, tree, outer => eager tree outer
  | _ + 1, .leaf result, outer => result outer
  | fuel + 1, .split count major forwarded _ _ load tag branch, outer =>
    let fields := load outer
    direct fuel (branch (tag (fields (count - major)))) (lookup count forwarded fields outer)

theorem nested (fuel : Nat) (tree : Tree α) (outer : Nat → α) :
    eager tree outer = direct fuel tree outer := by
  induction fuel generalizing tree outer with
  | zero => rfl
  | succ remaining ih =>
    cases tree with
    | leaf => rfl
    | split count major forwarded test arg load tag branch =>
      simp only [eager, direct]
      rw [selector count forwarded _ _ arg, projection count major _ _ test]
      apply ih

theorem bounded (base count p size : Nat)
    (field : 0 < p ∧ p ≤ count) (space : base + count ≤ size) :
    base ≤ base + count - p ∧ base + count - p < size ∧
    base + count - p = base + (count - p) := by omega

theorem reserve (left spent budget : Nat) (available : left < budget) (cost : spent ≤ budget) :
    (if spent > left then none else some (left - (budget - (budget - spent)))) =
      (if left < spent then none else some (left - spent)) ∧
    budget - left > 0 := by
  have eq : budget - (budget - spent) = spent := by omega
  simp [eq, show budget - left > 0 by omega]

end Route
