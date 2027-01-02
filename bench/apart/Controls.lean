namespace Controls

def projected (n : Nat) : Bool :=
  (Nat.rec (motive := fun _ => Bool × Bool) (false, true) (fun _ _ => (true, false)) n).1

noncomputable def branch (n : Nat) : Bool :=
  Bool.rec (motive := fun _ => Bool) false true (projected n)

def alias (n : Nat) : Bool := (fun y => projected y) n

inductive Hidden : Prop where
  | wrap (n : Nat)

inductive Indexed : Nat → Type where
  | mk (n : Nat) : Indexed 0

structure Cell where
  data : Nat
  proof : Hidden

theorem seed : (1 : Nat) = 1 := Eq.refl 1
theorem literal : (257 : Nat) = 257 := Eq.refl 257
theorem beta : ((fun x : Nat => x) 1) = 1 := Eq.trans rfl rfl
theorem boxed : Cell.mk 1 (.wrap 0) = Cell.mk 1 (.wrap 0) := rfl
theorem irrelevant : Cell.mk 1 (.wrap 1) = Cell.mk 1 (.wrap 1) := rfl
theorem field : Cell.mk 2 (.wrap 0) = Cell.mk 2 (.wrap 0) := rfl
theorem index : Indexed.mk 1 = Indexed.mk 1 := rfl
theorem fallback : Indexed.mk 2 = Indexed.mk 2 := rfl
theorem proj (n : Nat) : projected n = projected n := rfl
theorem stuck (n : Nat) : branch n = branch n := rfl
theorem same (n : Nat) : alias n = alias n := Eq.trans rfl rfl
theorem iota : projected 0 = projected 0 := rfl
theorem reduced : branch 0 = branch 0 := rfl
theorem proof : Hidden.wrap 0 = Hidden.wrap 0 := rfl
theorem erased : Hidden.wrap 1 = Hidden.wrap 1 := rfl
theorem raw (x : Cell) : x = x := rfl
theorem eta (x : Cell) : Cell.mk x.data x.proof = x := Eq.trans rfl rfl
theorem unit (x : Unit) : x = x := rfl
theorem unique (_x : Unit) : () = () := rfl

end Controls
