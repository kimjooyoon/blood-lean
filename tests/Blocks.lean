import Init

namespace Blocks

inductive Empty where

inductive Tag where
  | left
  | right

inductive AtTag : Tag → Type where
  | atLeft : AtTag .left
  | atRight : AtTag .right

inductive Identity (α : Sort u) (x : α) : α → Prop where
  | same : Identity α x x

inductive Witness (P : Prop) : Prop where
  | intro : P → Witness P

inductive One : Prop where
  | intro

inductive Either (P Q : Prop) : Prop where
  | left : P → Either P Q
  | right : Q → Either P Q

inductive Chain where
  | nil
  | next : Chain → Chain

inductive Wide (α : Type u) : Type u where
  | leaf : α → Wide α
  | children : (Tag → Wide α) → Wide α

inductive Spine (α : Type u) : Type u where
  | nil
  | cons : α → Spine α → Spine α

inductive Rose (α : Type u) : Type u where
  | leaf : α → Rose α
  | node : Spine (Rose α) → Rose α

mutual
  inductive Even where
    | zero
    | succ : Odd → Even
  inductive Odd where
    | succ : Even → Odd
end

inductive SigmaPair (α : Type u) (β : α → Type v) : Type (max u v) where
  | intro : (x : α) → β x → SigmaPair α β

theorem keep (α : Type u) (p : Prop) (h : p) (t : Wide α) : p :=
  Wide.rec (motive := fun _ => p) (fun _ => h) (fun _ ih => ih .left) t

theorem reduce (p q : Prop) (h : p) (_k : q) : p :=
  Tag.rec (motive := fun _ => p) h h .right

end Blocks
