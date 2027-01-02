namespace ComposeTest

universe u

def choose {α : Type u} (n : Nat) (a b : α)
    (zero : α → α → α) (succ : Nat → α → α → α) : α :=
  Nat.casesOn (motive := fun _ => α → α → α) n
    (fun x y => zero x y) (fun k x y => succ k x y) b a

def route {α : Type u} (n : Nat) (a b : α) :=
  choose n a b (fun x _ => x) (fun _ _ y => y)

def twice (n a : Nat) (z : Nat → Nat → Nat) (s : Nat → Nat → Nat → Nat) :=
  Nat.casesOn (motive := fun _ => Nat → Nat → Nat) n
    (fun x y => z x y) (fun k x y => s k x y) a a

def dup (n : Nat) := twice n 7 (fun x _ => x) (fun k x y => x + y + k)

def more (n a b : Nat) (z : Nat → Nat → Nat → Nat) (s : Nat → Nat → Nat → Nat → Nat) :=
  Nat.casesOn (motive := fun _ => Nat → Nat → Nat → Nat) n
    (fun x y => z x y) (fun k x y => s k x y) b a

def add (n : Nat) := more n 3 8 (fun x _ q => x + q) (fun k _ y q => k + y + q) 5

def indirect (n a : Nat) (z : Nat → Nat) (s : Nat → Nat → Nat) :=
  Nat.casesOn (motive := fun _ => Nat → Nat) n
    (fun x => z x) (fun k x => s k x) (Nat.succ a)

def other (n : Nat) := indirect n 6 (fun x => x) (fun k x => x + k)

theorem swapped : route 0 3 8 = 8 := rfl
theorem selected : route 1 3 8 = 3 := rfl
theorem nonzero : route 5 3 8 = 3 := rfl
theorem repeated : dup 0 = 7 := rfl
theorem pred : dup 4 = 17 := rfl
theorem extra : add 0 = 13 := rfl
theorem after : add 4 = 11 := rfl
theorem guarded : other 0 = 7 := rfl
theorem fallback : other 6 = 12 := rfl
theorem generic {α : Type u} (x y : α) : (route 0 x y, route 5 x y) = (y,x) := rfl

end ComposeTest
