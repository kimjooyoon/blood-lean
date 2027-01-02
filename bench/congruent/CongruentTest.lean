namespace CongruentTest

set_option maxRecDepth 8192

def spin (n : Nat) (b : Bool) : Bool :=
  Nat.rec (motive := fun _ => Bool) b (fun _ v => !(!v)) n

def read (_p : Prop) (q : Nat × Bool) : Bool := spin q.1 q.2
def flip (_p : Prop) (q : Nat × Bool) : Bool := !(spin q.1 q.2)

def agree (x y : Bool) : Bool :=
  Bool.casesOn (motive := fun _ => Bool) x
    (Bool.casesOn (motive := fun _ => Bool) y true false)
    (Bool.casesOn (motive := fun _ => Bool) y false true)

def step (n : Nat) := n + 1

theorem sameTrue :
    agree (read (∀ k : Nat, k = 0) (380,true))
          (read (∀ k : Nat, k + 0 = 0) (step 379,true)) = true := rfl

theorem sameFalse :
    agree (read (∀ k : Nat, k = 1) (382,false))
          (read (∀ k : Nat, k = step 0) (step 381,false)) = true := rfl

theorem otherData :
    agree (read (∀ k : Nat, k = 0) (384,true))
          (read (∀ k : Nat, k = 0) (384,false)) = false := rfl

theorem otherHead :
    agree (read (∀ k : Nat, k = 0) (386,true))
          (flip (∀ k : Nat, k = 0) (386,true)) = false := rfl

theorem otherType :
    agree (read (∀ k : Nat, k = 0) (388,true))
          (read (∀ k : Nat, k = 1) (388,true)) = true := rfl

def delay (n : Nat) (q : Nat × Bool) :=
  Nat.rec (motive := fun _ => Nat × Bool) q (fun _ v => v) n

theorem timeout :
    agree (read (∀ k : Nat, k = 0) (390,true))
          (read (∀ k : Nat, k = 0) (delay 320 (390,false))) = false := rfl

theorem captured (n : Nat) :
    agree (read (∀ k : Nat, k = n) (392,true))
          (read (∀ k : Nat, k = n) (step 391,true)) = true := rfl

end CongruentTest
