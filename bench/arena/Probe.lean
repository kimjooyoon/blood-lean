prelude
import Init.Prelude

universe u

namespace ArenaProbe

inductive Wrap (α : Type u) : Type u where
  | mk : α → Wrap α

def select (_a _b x : Prop) : Prop :=
  let t : Prop := x
  (fun z : Prop => z) t

theorem intro (p q : Prop) (h : p) : select p q p :=
  let f : p → p := fun y => y
  f h

theorem out (p q : Prop) (h : select p q p) : p := h

noncomputable def castWrap (α : Type u) (x : Wrap α) : Wrap α :=
  Wrap.rec (motive := fun _ => Wrap α) (fun v => Wrap.mk v) x

end ArenaProbe
