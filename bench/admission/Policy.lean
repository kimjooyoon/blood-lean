import Std

namespace Admission

inductive Field where
  | value
  | type
deriving DecidableEq

variable {K V : Type} [DecidableEq K]

abbrev Cache (K V : Type) := Nat → Field → Option (K × V)

structure Query (K : Type) where
  key : K
  field : Field
  shared : Bool
  copy : Bool
  closed : Bool

def admit (q : Query K) : Bool := q.shared || q.copy || q.closed

def read (slot : K → Nat) (c : Cache K V) (q : Query K) : Option V :=
  match c (slot q.key) q.field with
  | some (k,v) => if k = q.key then some v else none
  | none => none

def Valid (ref : K → Field → V) (c : Cache K V) :=
  ∀ i f k v, c i f = some (k,v) → v = ref k f

def write (slot : K → Nat) (c : Cache K V) (k : K) (row : Field → Option V) : Cache K V :=
  fun i f => if i = slot k then (row f).map (fun v => (k,v)) else c i f

variable (ref : K → Field → V) (slot : K → Nat)

theorem hit {c : Cache K V} (ok : Valid ref c) (q : Query K) (v : V)
    (h : read slot c q = some v) : v = ref q.key q.field := by
  unfold read at h
  split at h
  · rename_i k x eq
    split at h
    · rename_i same
      cases same
      cases h
      exact ok _ _ _ _ eq
    · contradiction
  · contradiction

theorem collision (c : Cache K V) (k : K) (row : Field → Option V) (q : Query K)
    (diff : k ≠ q.key) (alias : slot k = slot q.key) :
    read slot (write slot c k row) q = none := by
  cases h : row q.field <;> simp [read, write, alias, h, diff]

omit [DecidableEq K] in
theorem preserve {c : Cache K V} (ok : Valid ref c) (k : K) (row : Field → Option V)
    (sound : ∀ f v, row f = some v → v = ref k f) :
    Valid ref (write slot c k row) := by
  intro i f key v h
  unfold write at h
  split at h
  · cases eq : row f with
    | none => simp [eq] at h
    | some x =>
      simp [eq] at h
      rcases h with ⟨rfl,rfl⟩
      exact sound _ _ eq
  · exact ok _ _ _ _ h

def fill (q : Query K) : Field → Option V :=
  fun f => if f = q.field then some (ref q.key f) else none

omit [DecidableEq K] in
theorem fill_valid {c : Cache K V} (ok : Valid ref c) (q : Query K) :
    Valid ref (write slot c q.key (fill ref q)) := by
  apply preserve ref slot ok
  intro f v hv
  unfold fill at hv
  split at hv
  · exact (Option.some.inj hv).symm
  · contradiction

def run (policy : Query K → Bool) : Cache K V → List (Query K) → List V
  | _, [] => []
  | c, q :: rest =>
    if policy q then
      match read slot c q with
      | some v => v :: run policy c rest
      | none => ref q.key q.field :: run policy (write slot c q.key (fill ref q)) rest
    else ref q.key q.field :: run policy c rest

theorem answers (policy : Query K → Bool) {c : Cache K V} (ok : Valid ref c)
    (queries : List (Query K)) :
    run ref slot policy c queries = queries.map (fun q => ref q.key q.field) := by
  induction queries generalizing c with
  | nil => rfl
  | cons q rest ih =>
    rw [run, List.map_cons]
    split
    · split
      · rename_i v h
        rw [hit ref slot ok q v h, ih ok]
      · rw [ih (fill_valid ref slot ok q)]
    · rw [ih ok]

theorem selective {c : Cache K V} (ok : Valid ref c) (qs : List (Query K)) :
    run ref slot admit c qs = run ref slot (fun _ => true) c qs := by
  rw [answers ref slot _ ok, answers ref slot _ ok]

end Admission
