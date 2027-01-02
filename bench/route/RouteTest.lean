namespace RouteTest

inductive Packet where
  | wrap (tag : Bool) (value : Nat)

noncomputable def select (x : Packet) (f g : Nat → Nat) : Nat :=
  Packet.casesOn (motive := fun _ => Nat) x (fun b p =>
    Bool.casesOn (motive := fun _ => Nat → Nat) b (fun a => f a) (fun a => g a) p)

noncomputable def consume (x y : Packet) : Nat :=
  select x (fun i => select y (fun _ => i) (fun j => j))
    (fun i => select y (fun j => j) (fun _ => i))

theorem warm (n : Nat) :
    select (.wrap true n) (fun _ => 0) (fun x => x) = n := rfl

theorem ff (n m : Nat) : consume (.wrap false n) (.wrap false m) = n := rfl
theorem ft (n m : Nat) : consume (.wrap false n) (.wrap true m) = m := rfl
theorem tf (n m : Nat) : consume (.wrap true n) (.wrap false m) = m := rfl
theorem tt (n m : Nat) : consume (.wrap true n) (.wrap true m) = n := rfl

end RouteTest
