namespace Elim

universe u
variable {α : Type u}

inductive Spine (α : Type u) where
  | nil
  | link (item : α) (rest : Spine α)

inductive Fork (α : Type u) where
  | tip (item : α)
  | split (l r : Fork α)

def two (b : Bool) (x y : α) : α :=
  Bool.casesOn (motive := fun _ => α → α → α) b (fun a _ => a) (fun _ c => c) x y

def capture (b : Bool) (x y : α) : α :=
  Bool.casesOn (motive := fun _ => α → α) b (fun _ => x) (fun v => v) y

def view (s : Spine α) (x y : α) : α :=
  Spine.casesOn (motive := fun _ => α → α → α) s
    (fun _ c => c) (fun a _ _ _ => a) x y

def pass (s : Spine α) (x y : α) : α :=
  Spine.casesOn (motive := fun _ => α → α → α) s
    (fun b _ => b) (fun _ _ c _ => c) x y

def step (n : Nat) (x y : α) : α :=
  Nat.casesOn (motive := fun _ => α → α) n (fun a => a)
    (fun k a => Nat.casesOn (motive := fun _ => α) k x (fun _ => a)) y

noncomputable def acc (s : Spine α) (d : α) : α × α :=
  Spine.rec (motive := fun _ => α × α) (d, d) (fun a _ ih => (a, ih.1)) s

noncomputable def tree (s : Fork α) : α × α :=
  Fork.rec (motive := fun _ => α × α) (fun a => (a, a))
    (fun _ _ ihl ihr => (ihl.1, ihr.2)) s

def edge11 (b : Bool) (x y : α) : α :=
  Bool.casesOn (motive := fun _ => α → α → α → α → α → α → α → α → α → α → α → α) b
    (fun a _ _ _ _ _ _ _ _ _ _ => a) (fun _ _ _ _ _ _ _ _ _ _ z => z)
    x y y y y y y y y y y

def edge12 (b : Bool) (x y : α) : α :=
  Bool.casesOn (motive := fun _ => α → α → α → α → α → α → α → α → α → α → α → α → α) b
    (fun a _ _ _ _ _ _ _ _ _ _ _ => a) (fun _ _ _ _ _ _ _ _ _ _ _ z => z)
    x y y y y y y y y y y y

theorem left (x _y _z : α) : x = x := Eq.refl x

theorem falseTwo (x y _z : α) : two false x y = x := Eq.refl x

theorem falseCapture (x _y z : α) : capture false x z = x := Eq.refl x

theorem passLink (x y z : α) : pass (.link z .nil) x y = x := Eq.refl x

theorem stepOne (x y _z : α) : step 1 x y = x := Eq.refl x

theorem linkFst (x y z : α) : (acc (.link x (.link y .nil)) z).1 = x := Eq.refl x

theorem treeFst (x _y z : α) : (tree (.split (.tip x) (.tip z))).1 = x := Eq.refl x

theorem smallFirst (x y _z : α) : edge11 false x y = x := Eq.refl x

theorem longFirst (x y _z : α) : edge12 false x y = x := Eq.refl x

theorem middle (_x y _z : α) : y = y := Eq.refl y

theorem trueTwo (x y _z : α) : two true x y = y := Eq.refl y

theorem trueCapture (_x y z : α) : capture true z y = y := Eq.refl y

theorem nilView (_x y z : α) : view .nil z y = y := Eq.refl y

theorem stepZero (x y _z : α) : step 0 x y = y := Eq.refl y

theorem stepBig (x y _z : α) : step 135 x y = y := Eq.refl y

theorem linkSnd (x y z : α) : (acc (.link x (.link y .nil)) z).2 = y := Eq.refl y

theorem smallLast (x y _z : α) : edge11 true x y = y := Eq.refl y

theorem longLast (x y _z : α) : edge12 true x y = y := Eq.refl y

theorem right (_x _y z : α) : z = z := Eq.refl z

theorem nilAcc (_x _y z : α) : (acc .nil z).1 = z := Eq.refl z

theorem linkView (x y z : α) : view (.link z (.link x .nil)) x y = z := Eq.refl z

theorem nested (x y z : α) : pass .nil (capture true x z) y = z := Eq.refl z

theorem nilTail (x _y z : α) : (acc (.link x .nil) z).2 = z := Eq.refl z

theorem treeSnd (x _y z : α) : (tree (.split (.tip x) (.tip z))).2 = z := Eq.refl z

end Elim
