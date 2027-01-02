namespace RelayTest

universe u v w

def pipe {A : Type u} {B : A → Sort v} {C : A → Sort w}
    (g h : (a : A) → B a → B a) (k : (a : A) → B a → C a) (x : A) (y : B x) : C x :=
  let first := fun a b => k a (h a b)
  let second := fun a b => first a (g a b)
  second x y

def take (f : Nat → Nat → Nat) (x y : Nat) : Nat :=
  pipe (B := fun _ => Nat) (C := fun _ => Nat)
    (fun _ b => Nat.succ b) (fun _ b => Nat.succ b) f x y

theorem dependentCase {A : Type u} {B : A → Sort v} {C : A → Sort w}
    (g h : (a : A) → B a → B a) (k : (a : A) → B a → C a) (x : A) (y : B x) :
    pipe g h k x y = k x (h x (g x y)) := rfl

theorem keep (x y : Nat) : take (fun a _ => a) x y = x := rfl
theorem send (x y : Nat) : take (fun _ b => b) x y = Nat.succ (Nat.succ y) := rfl
theorem both (x y : Nat) : take (fun a b => Nat.add a b) x y = x + Nat.succ (Nat.succ y) := rfl
theorem capture (x y : Nat) : take (fun _ _ => x) x y = x := rfl
theorem ignore (x y : Nat) : take (fun _ _ => y) x y = y := rfl

theorem le (x : Nat) : Nat.ble (Nat.succ (Nat.succ 0)) (Nat.succ (Nat.succ x)) = true := rfl
theorem gt : Nat.ble 3 2 = false := rfl
theorem eq : Nat.ble 3 3 = true := rfl

end RelayTest
