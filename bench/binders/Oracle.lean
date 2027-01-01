import Export.Parse
import Lean

open Lean

private def key (tag a b c : Nat) : Nat :=
  a + 1048576 * (b + 1048576 * (c + 1048576 * tag))

theorem key_exact {t a b c u x y z : Nat}
    (ht : t < 16) (ha : a < 1048576) (hb : b < 1048576) (hc : c < 1048576)
    (hu : u < 16) (hx : x < 1048576) (hy : y < 1048576) (hz : z < 1048576) :
    key t a b c < 2^64 ∧ key u x y z < 2^64 ∧ (key t a b c = key u x y z ↔ t = u ∧ a = x ∧ b = y ∧ c = z) := by
  unfold key
  omega

structure Slot where
  outer : Nat
  inner : Nat
  form : Nat
  deriving FromJson, BEq, Hashable

private def prop := mkSort Level.zero
private def typ := mkSort Level.one
private def lam := mkLambda .anonymous .default
private def allE := mkForall .anonymous .default
private def varE := mkBVar

private def shape (s : Slot) : Expr × Expr := Id.run do
  let ⟨n, m, k⟩ := s
  let mut ty := prop
  let mut body := prop
  let mut domains := []
  if k < 6 then
    if k == 3 then ty := typ
    domains := List.replicate (n+1) prop
    let arg := if k == 0 || k == 3 then m+1 else m
    body := mkApp (lam prop (varE 0)) (varE arg)
    for i in [0:m] do
      body := mkLet .anonymous prop (varE (m-i)) body
    if k < 4 then
      body := mkLet .anonymous (if k == 2 then prop else typ) prop body
    else
      let left := mkLet .anonymous prop (varE 0) body
      let right := if k == 4 then mkLet .anonymous prop (varE 0) body true else mkLet .anonymous typ prop body
      body := mkApp2 (lam prop (lam prop (varE 1))) left right
  else
    let (x,y) := if [10,11,12,13,15].contains k then (0,2) else (2,0)
    ty := varE (n+1+if k == 9 || k == 13 then y else x)
    let z := if k == 7 || k == 11 then n+m+2+y else if k ≥ 14 then n+m+2+x else m
    body := mkApp (lam (varE (m+1)) (varE 0)) (varE z)
    for i in [0:m] do
      body := mkLet .anonymous prop (varE (m-i)) body
    let witness := varE (n+1+if k == 8 || k == 12 then y else x)
    body := mkLet .anonymous prop (varE (n+1+x)) (mkLet .anonymous (varE 0) witness body)
    domains := [prop, varE 0, prop, varE 0] ++ List.replicate n prop
  return (domains.foldr allE ty, domains.foldr lam body)

private def verdict (env : Kernel.Environment) (d : Declaration) : IO Char := do
  match env.addDeclCore 0 0 d (cancelTk? := none) with
  | .ok _ => return '1'
  | .error (.declTypeMismatch ..) => return '0'
  | .error (.appTypeMismatch ..) => return 'A'
  | .error (.letTypeMismatch ..) => return 'L'
  | .error ex => throw <| IO.userError (← ex.toMessageData {} |>.toString)

private def readEnv (path : String) : IO Export.ExportedEnv := do
  let e ← IO.FS.withFile path .read fun f => Export.parseStream (.ofHandle f)
  unless e.constMap.size == e.constOrder.size do throw <| IO.userError "duplicate"
  return e

private def ordered (path : String) : IO Unit := do
  let data ← readEnv path
  let mut env := (← mkEmptyEnvironment).toKernelEnv
  for name in data.constOrder do
    let some c := data.constMap[name]? | throw <| IO.userError "missing"
    let d ← match c with
      | .thmInfo v => pure (Declaration.thmDecl v)
      | .defnInfo v => pure (Declaration.defnDecl v)
      | _ => throw <| IO.userError "kind"
    match env.addDeclCore 0 0 d (cancelTk? := none) with
    | .ok e => env := e
    | .error _ =>
      IO.println s!"{name} {← verdict env d}"
      return
  IO.println s!"accepted {data.constOrder.size}"

def main (args : List String) : IO Unit := do
  if let ["ordered", path] := args then return ← ordered path
  let [dir] := args | throw <| IO.userError "dir"
  let xs : Array Slot ← IO.ofExcept <| (Json.parse (← IO.FS.readFile s!"{dir}/cases.json")).bind fromJson?
  let data ← readEnv s!"{dir}/pack.ndjson"
  unless xs.size == 1456 && (Std.HashSet.ofArray xs).size == xs.size && data.constOrder.size == xs.size+1 do
    throw <| IO.userError "count"
  let some (.thmInfo anchor) := data.constMap[`slot1]? | throw <| IO.userError "anchor"
  let empty := (← mkEmptyEnvironment).toKernelEnv
  let .ok env := empty.addDeclCore 0 0 (.thmDecl anchor) (cancelTk? := none) | throw <| IO.userError "anchor type"
  let mut result := ""
  for h : i in [:xs.size] do
    let s := xs[i]
    unless s.form < 16 && s.outer ≤ 256 && s.inner ≤ 256 do throw <| IO.userError "range"
    let name := Name.mkSimple s!"slot{i+2}"
    let (t,b) := shape s
    let some c := data.constMap[name]? | throw <| IO.userError "missing"
    unless data.constOrder[i+1]? == some name && c.name == name && c.levelParams.isEmpty &&
        c.type.equal t && !c.isUnsafe && !c.isPartial do throw <| IO.userError s!"shape {i}"
    let d ← match c with
      | .thmInfo v => do
        unless s.form ≥ 6 && v.value.equal b && v.all == [name] do throw <| IO.userError s!"theorem {i}"
        pure (Declaration.thmDecl v)
      | .defnInfo v => do
        unless s.form < 6 && v.value.equal b && v.all == [name] do throw <| IO.userError s!"def {i}"
        pure (Declaration.defnDecl v)
      | _ => throw <| IO.userError "kind"
    result := result.push (← verdict env d)
  IO.println result
