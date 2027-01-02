namespace TrailTest

universe u

def seek {α : Type u} (z : α) : List α → Nat → α
  | x :: _, 0 => x
  | _ :: xs, i+1 => seek z xs i
  | [], _ => z

def row : List Nat := [5,2,7,4,3,0,1,6]
def other : List Nat := [5,2,7,4,3,0,8,6]
def read := seek 9 row

theorem later : read 6 = 1 := rfl
theorem shorter : (read 6, read 3) = (1,4) := rfl
theorem longer : (read 3, read 6) = (4,1) := rfl
theorem switched : (read 6, seek 9 other 6) = (1,8) := rfl
theorem outside : (read 5, read 8) = (0,9) := rfl
theorem nested : read (read (read 3)) = 4 := rfl
theorem fallback : seek 9 row 40 = 9 := rfl
theorem altered : seek 11 row 40 = 11 := rfl
theorem wide : read 18446744073709551620 = 9 := rfl
theorem generic {α : Type u} (z x y : α) :
    (seek z [x,y,x,y,x,y] 5, seek x [z,y,x,y,x,y] 2) = (y,x) := rfl

end TrailTest
