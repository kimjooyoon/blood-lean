namespace Transport

variable {A B : Type} (a b : A) (x : B)

theorem seed (_h : a = b) : x = x := rfl

theorem control (_h : a = b) : x = x := Eq.trans rfl rfl

theorem constant (h : a = b) :
    Eq.rec (motive := fun _ _ => B) x h = x := by
  cases h
  rfl

theorem projected (h : a = b) :
    Eq.rec (motive := fun z _ => z.1) x (congrArg (fun z => (B, z)) h) = x := by
  cases h
  rfl

theorem reduced (h : a = (fun t => t) a) :
    Eq.rec (motive := fun _ _ => B) x h = x := rfl

theorem irrelevant {P : Prop} (p q : P) (h : p = q) :
    Eq.rec (motive := fun _ _ => B) x h = x := rfl

end Transport
