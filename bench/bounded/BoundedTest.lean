namespace BoundedTest

set_option maxRecDepth 8192

def delay (n x : Nat) : Nat :=
  Nat.rec (motive := fun _ => Nat) x (fun _ r => r) n

def keep (x : Nat) : Nat := x
def omitArg (_x : Nat) : Nat := 2
def left (x _y : Nat) : Nat := x
def right (_x y : Nat) : Nat := y
def lift (f : Nat → Nat) (x : Nat) := f (x + 1)

theorem early : keep (delay 1 2) = keep 2 := rfl
theorem neighbor : keep (delay 2 3) = keep 3 := rfl
theorem late : keep (delay 96 2) = keep 2 := rfl
theorem erased : omitArg (delay 97 4) = omitArg (delay 98 7) := rfl
theorem first : left (delay 99 3) 4 = left 3 (delay 100 11) := rfl
theorem second : right 4 (delay 101 2) = right (delay 102 11) 2 := rfl
theorem higher : lift keep (delay 103 2) = lift keep 2 := rfl
theorem lambda : lift (fun _ => 2) (delay 104 8) = lift (fun _ => 2) 9 := rfl

end BoundedTest
