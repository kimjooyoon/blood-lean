namespace WitnessTest

structure Answer where
  flag : Bool
  reason : flag = flag

def bit (x : Nat) : Fin 2 := ⟨x % 2, Nat.mod_lt x (by decide)⟩
def test (p : Nat) (x y : Fin 2) : Answer :=
  ⟨Nat.beq (x.val + p) y.val, rfl⟩

def choose (a : Answer) (no : false = false → Nat) (yes : true = true → Nat) : Nat :=
  match a with
  | ⟨false, h⟩ => no h
  | ⟨true, h⟩ => yes h

def retain (b : Bool) (_ : b = b) (n : Nat) := n

def run (f : Nat → Fin 2 → Fin 2 → Answer) (p i j : Nat) :=
  choose (f p (bit i) (bit j)) (fun h => retain false h 2) (fun h => retain true h 7)

def probe := run test

def flipped (p : Nat) (x y : Fin 2) : Answer :=
  ⟨!(Nat.beq (x.val + p) y.val), rfl⟩

structure Both (n : Nat) where
  first : Nat
  second : Nat

def point (i : Nat) : Both 0 := ⟨0, i % 2⟩
def other (p : Nat) (x y : Both 0) : Answer :=
  ⟨Nat.beq (x.second + p) y.second, rfl⟩
def data (i j : Nat) :=
  choose (other 0 (point i) (point j)) (fun h => retain false h 2) (fun h => retain true h 7)


def pairs := probe 0 0 2 + probe 0 2 4 + probe 0 4 6
def mixed := probe 0 0 2 + probe 0 2 3 + probe 0 4 5
def offset := probe 0 0 2 + probe 1 2 4 + probe 0 4 6

def heads := probe 0 0 2 + run flipped 0 2 4 + run flipped 0 4 6
def tails := data 0 2 + data 2 3 + data 4 5

theorem allTrue : pairs = 21 := rfl
theorem changed : mixed = 11 := rfl
theorem shifted : offset = 16 := rfl

theorem reversed : heads = 11 := rfl
theorem secondData : tails = 11 := rfl
theorem collision : probe 0 0 2 + probe 0 2 3 + probe 0 4 5 = 11 := rfl

end WitnessTest
