inductive Fan (α : Type u) where
  | nil
  | one (x : α)
  | many (x y z : α) (tail : Fan α)

def choose (xs : Fan α) (a b : α) : α :=
  match xs with
  | .nil => a
  | .one _ => b
  | .many _ y _ _ => y

theorem pickNil (x y : α) : choose .nil x y = x := rfl
theorem pickOne (x y : α) : choose (.one x) x y = y := rfl
theorem pickMany (x y z : α) : choose (.many x y z .nil) z x = y := rfl

def dormant : Bool := false
def takeLeft (b : Bool) : Bool := match b with
  | true => true
  | false => dormant

theorem pickTrue : takeLeft true = true := rfl

def stepNat (n : Nat) : Nat := match n with
  | 0 => 9
  | k + 1 => k

theorem stepZero : stepNat 0 = 9 := rfl
theorem stepSucc : stepNat 37 = 36 := rfl
