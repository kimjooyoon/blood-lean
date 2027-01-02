namespace PivotTest

universe u

def seek {α : Type u} : List α → Nat → Option α
  | x :: _, 0 => some x
  | _ :: xs, n + 1 => seek xs n
  | [], _ => none

theorem found {α : Type u} (a b c d : α) : seek [a,b,c,d] 3 = some d := rfl
theorem middle {α : Type u} (a b c d : α) : seek [a,b,c,d] 2 = some c := rfl
theorem lost {α : Type u} (a b c d : α) : seek [a,b,c,d] 4 = none := rfl
theorem first {α : Type u} (a b c d : α) : seek [a,b,c,d] 0 = some a := rfl
theorem fresh : seek [1,2,3,4,5,6] 5 = some 6 := rfl
theorem reverse : seek [6,5,4,3,2,1] 5 = some 1 := rfl
theorem beyond : seek [1,2,3,4,5,6] 18446744073709551619 = none := rfl
theorem empty : seek ([] : List Nat) 5 = none := rfl

end PivotTest
