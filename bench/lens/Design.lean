import Std

namespace Lens

def order : List Nat := [0, 1, 5, 2, 4, 3]
def workers : List Nat := [2, 4, 6, 8, 10, 12]
def rounds : List (List Nat) :=
  (List.range 6).map fun r => order.map fun k => 2 * (1 + (k + r) % 6)

def once (xs : List Nat) : Bool :=
  xs.length == 6 && workers.all fun w => xs.count w == 1

def transitions : List (Nat × Nat) := rounds.flatMap fun xs => xs.zip xs.tail

theorem rows : rounds.length = 6 ∧ rounds.all once = true := by decide +kernel

theorem positions :
    ((List.range 6).all fun j => once (rounds.map fun xs => xs[j]!)) = true := by
  decide +kernel

theorem predecessors :
    (workers.all fun a => workers.all fun b =>
      transitions.count (a, b) == (if a == b then 0 else 1)) = true := by
  decide +kernel

#eval IO.println rounds.flatten

end Lens
