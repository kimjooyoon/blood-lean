namespace CastProbe

universe u

def move {n m : Nat} (A : Nat → Sort u) (p : n = m) (x : A n) : A m :=
  Eq.rec (motive := fun k _ => A k) x p

theorem selfEq (n m : Nat) (_p : n = m) : n = n := rfl
theorem openEq (n m : Nat) (p : n = m) : n = m := p

theorem source (A : Nat → Sort u) (n m : Nat) (_p _q : n = m) (x _y : A n) : x = x := rfl
theorem cycle (A : Nat → Sort u) (n m : Nat) (p _q : n = m) (x _y : A n) :
    move A (p.trans p.symm) x = x := rfl
theorem nested (A : Nat → Sort u) (n m : Nat) (p _q : n = m) (x _y : A n) :
    move A p.symm (move A p x) = x := by
  cases p
  rfl
theorem values (A : Nat → Sort u) (n m : Nat) (_p _q : n = m) (_x y : A n) : y = y := rfl
theorem paths (A : Nat → Sort u) (n m : Nat) (p q : n = m) (x _y : A n) :
    move A p x = move A q x := rfl
theorem samePath (A : Nat → Sort u) (n m : Nat) (p _q : n = m) (x _y : A n) :
    move A p x = move A p x := Eq.symm (Eq.refl (move A p x))
theorem otherPath (A : Nat → Sort u) (n m : Nat) (p q : n = m) (_x y : A n) :
    move A p y = move A q y := rfl
theorem propFirst (P : Prop) (p _q : P) : p = p := rfl
theorem propBoth (P : Prop) (p q : P) : p = q := Eq.symm (Eq.refl q)

end CastProbe
