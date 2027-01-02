namespace FieldsTest

inductive Tag where
  | empty
  | pair (a b : Nat)
  | triple (a b c : Nat)

def nest (x y : Tag) (other : Nat)
    (two : Nat → Nat → Nat → Nat → Nat) (three : Nat → Nat → Nat → Nat → Nat → Nat) : Nat :=
  Tag.casesOn (motive := fun _ => Nat) x other
    (fun a b => Tag.casesOn (motive := fun _ => Nat) y other
      (fun c d => two a b c d) (fun c d e => three a b c d e))
    (fun _ _ _ => other)

def dots (x y : Tag) :=
  nest x y 21 (fun a b c d => a + b * 2 + c * 3 + d * 5)
    (fun a b c d e => e + a * 2 + d * 3 + b * 5 + c * 7)

def skip (x y : Tag) := nest x y 25 (fun _ _ c _ => c) (fun _ _ _ _ e => e)

def choose (t y z : Tag) (fallback : Nat)
    (act : Nat → Nat → Nat → Nat → Nat → Nat → Nat → Nat) : Nat :=
  Tag.casesOn (motive := fun _ => Tag → Nat) t (fun _ => fallback)
    (fun a b u => Tag.casesOn (motive := fun _ => Nat) u fallback
      (fun c d => Tag.casesOn (motive := fun _ => Nat) z fallback
        (fun e f => act a b c d e f e) (fun _ _ _ => fallback))
      (fun _ _ _ => fallback))
    (fun _ _ _ _ => fallback) y

def permute (x y z : Tag) :=
  choose x y z 41 (fun a b c d e f g => a + b*2 + c*3 + d*5 + e*7 + f*11 + g*13)

def third (x y z : Tag) := choose x y z 52 (fun _ _ c _ _ _ _ => c)

theorem start : dots (.pair 1 2) (.pair 3 4) = 34 := rfl
theorem permuted : dots (.pair 1 2) (.pair 4 3) = 32 := rfl
theorem sparse : skip (.pair 1 2) (.pair 34 0) = 34 := rfl
theorem oddWidth : dots (.pair 1 2) (.triple 3 4 5) = 50 := rfl
theorem firstSwap : dots (.pair 2 1) (.triple 3 4 5) = 47 := rfl
theorem lastOnly : skip (.pair 1 2) (.triple 3 4 50) = 50 := rfl
theorem noFields : dots (.pair 1 2) .empty = 21 := rfl
theorem path : permute (.pair 1 2) (.pair 3 4) (.pair 5 6) = 200 := rfl
theorem changed : permute (.pair 1 2) (.pair 3 4) (.pair 6 5) = 209 := rfl
theorem pathSparse : third (.pair 9 8) (.pair 200 7) (.pair 3 2) = 200 := rfl
theorem lastStop : permute (.pair 1 2) (.pair 3 4) .empty = 41 := rfl
theorem neutral (x : Tag) : permute x .empty .empty = 41 := by cases x <;> rfl
theorem captured (n : Nat) : third (.pair 1 2) (.pair n 3) (.pair 4 5) = n := rfl

end FieldsTest
