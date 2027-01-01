namespace Indirect

universe u
variable {α : Type u}

def select (b : Bool) (f g : α → α → α) (x y : α) : α :=
  Bool.casesOn (motive := fun _ => α → α → α) b f g x y

def selectOne (b : Bool) (f : α → α) (x y : α) : α :=
  Bool.casesOn (motive := fun _ => α → α) b f (fun _ => x) y

def selectNat (n : Nat) (f : Nat → α → α → α) (x y : α) : α :=
  Nat.casesOn (motive := fun _ => α → α → α) n (fun _ a => a) f x y

theorem left (x y : α) : select false (fun a _ => a) (fun _ b => b) x y = x := rfl
theorem right (x y : α) : select true (fun a _ => a) (fun _ b => b) x y = y := rfl
theorem outer (x y z : α) : select true (fun a _ => a) (fun _ _ => z) x y = z := rfl
theorem applied (x y : α) : selectOne false id x y = y := rfl
theorem constantFn (x y : α) : selectOne false (Function.const α x) x y = x := rfl
theorem pred (x y : α) : selectNat 2 (fun k a b => if k = 1 then a else b) x y = x := rfl
theorem zero (x y : α) : selectNat 0 (fun _ a _ => a) x y = y := rfl

end Indirect
