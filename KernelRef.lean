import Export.Parse
import Lean.Replay
import Lean.Data.Json

open Lean
deriving instance BEq for Lean.QuotKind, Lean.InductiveVal

abbrev Entries := Std.HashMap Name ConstantInfo

private def quotient : List Name := [`Quot, `Quot.mk, `Quot.lift, `Quot.ind]

private def validate (m : Entries) (env : Kernel.Environment) (roots : List Name) : IO Unit := do
  if quotient.any m.contains then
    for n in quotient do
      let some (.quotInfo original) := m[n]? | throw <| IO.userError s!"input quotient {n}"
      let some (.quotInfo actual) := env.find? n | throw <| IO.userError s!"missing {n}"
      unless actual.name == original.name && actual.levelParams == original.levelParams &&
        actual.type == original.type && actual.kind == original.kind do throw <| IO.userError s!"quotient {n}"
  for n in roots do
    unless (env.find? n).any (·.isTheorem) do throw <| IO.userError s!"missing theorem {n}"

private def insert (env : Kernel.Environment) (d : Declaration) : IO Kernel.Environment := do
  match env.addDeclCore 0 0 d (cancelTk? := none) with
  | .ok e => return e
  | .error ex => throw <| IO.userError (← ex.toMessageData {} |>.toString)

private def blockDecl (m : Entries) (x : InductiveVal) : IO Declaration := do
  unless x.all.contains x.name do throw <| IO.userError s!"inductive group {x.name}"
  let members ← x.all.mapM fun k => do
    let some (ConstantInfo.inductInfo v) := m[k]? | throw <| IO.userError s!"inductive {k}"
    let ctors ← v.ctors.mapM fun c => do
      let some (ConstantInfo.ctorInfo f) := m[c]? | throw <| IO.userError s!"ctor {c}"
      return Constructor.mk c f.type
    return InductiveType.mk k v.type ctors
  return .inductDecl x.levelParams x.numParams members false

private def agrees (env : Kernel.Environment) (ci : ConstantInfo) : Bool :=
  match ci, env.find? ci.name with
  | .inductInfo x, some (.inductInfo v) => x == v
  | .ctorInfo x, some (.ctorInfo v) => x == v
  | .recInfo x, some (.recInfo v) => x == v
  | _, _ => false

private def ordered (data : Export.ExportedEnv) (start : Kernel.Environment) (mutate : Bool) (targets : List Name := []) : IO Kernel.Environment := do
  let m := data.constMap
  let mut env := start
  for n in data.constOrder do
    let some ci := m[n]? | throw <| IO.userError s!"unknown {n}"
    match ci with
    | .axiomInfo x => env ← insert env (.axiomDecl x)
    | .defnInfo x => env ← insert env (.defnDecl x)
    | .opaqueInfo x => env ← insert env (.opaqueDecl x)
    | .thmInfo x =>
      if mutate && (targets.isEmpty || targets.contains n) then
        let bad := Declaration.thmDecl { x with value := x.type }
        match env.addDeclCore 0 0 bad (cancelTk? := none) with
        | .error (.declTypeMismatch ..) => pure ()
        | _ => throw <| IO.userError s!"expected type mismatch {n}"
      env ← insert env (.thmDecl x)
    | .quotInfo _ => if n == `Quot then env ← insert env .quotDecl
    | .inductInfo x =>
      if (env.find? n).isNone then env ← insert env (← blockDecl m x)
      unless agrees env ci do throw <| IO.userError s!"inductive metadata {n}"
    | .ctorInfo _ => unless agrees env ci do throw <| IO.userError s!"ctor {n}"
    | .recInfo _ => unless agrees env ci do throw <| IO.userError s!"recursor {n}"
  return env

private def check (data : Export.ExportedEnv) (roots : List Name) (direct : Bool) (mutate := false) : IO Nat := do
  let t ← IO.monoNanosNow
  let clean ← mkEmptyEnvironment
  let m := data.constMap
  for (k, ci) in m do
    if k != ci.name || ci.isUnsafe || ci.isPartial then throw <| IO.userError s!"invalid {k}"
    if ci.isAxiom && ![`propext, `Classical.choice, `Quot.sound].contains k then
      throw <| IO.userError s!"axiom {k}"
    if let .quotInfo _ := ci then
      unless quotient.contains k do throw <| IO.userError s!"unexpected quotient {k}"
  let env ← if direct then ordered data clean.toKernelEnv mutate roots else
    clean.toKernelEnv.replay (quotient.tail.foldl (fun acc n => acc.erase n) m)
  validate m env roots
  return (← IO.monoNanosNow) - t

private def pairOracle (path manifest : String) (total : Bool) : IO Unit := do
  let data ← IO.FS.withFile path .read fun f => Export.parseStream (.ofHandle f)
  unless data.constMap.size == data.constOrder.size do throw <| IO.userError "duplicate"
  let report ← IO.ofExcept <| Json.parse (← IO.FS.readFile manifest)
  let roots : Array String ← IO.ofExcept <| report.getObjValAs? (Array String) "roots"
  unless roots.size > 0 && (Std.HashSet.ofList roots.toList).size == roots.size do
    throw <| IO.userError "pair roots"
  let env ← ordered data (← mkEmptyEnvironment).toKernelEnv false
  validate data.constMap env (roots.toList.map String.toName)
  let testName := `bloodLeanPairTrial
  if (env.find? testName).isSome then throw <| IO.userError "test declaration collision"
  let thms : Array TheoremVal ← roots.mapM fun s => do
    let some (ConstantInfo.thmInfo x) := data.constMap[s.toName]? | throw <| IO.userError "not a theorem"
    pure x
  let mut rows := #[]
  for target in thms do
    let mut row := ""
    for donor in thms do
      if !total && donor.levelParams.length != target.levelParams.length then
        row := row.push '-'
        continue
      let levels := donor.levelParams.zipIdx.map fun (_, i) =>
        (target.levelParams[i]?.map mkLevelParam).getD Level.zero
      let value := donor.value.instantiateLevelParams donor.levelParams levels
      let test := Declaration.thmDecl { target with name := testName, all := [testName], value }
      match env.addDeclCore 0 0 test (cancelTk? := none) with
      | .ok _ => row := row.push '1'
      | .error (.declTypeMismatch ..) => row := row.push '0'
      | .error ex => throw <| IO.userError (← ex.toMessageData {} |>.toString)
    rows := rows.push row
  IO.println (Json.mkObj [("roots", toJson roots), ("rows", toJson rows)]).compress

private structure BlockVariant where
  key : String
  suffix : String
  stage : String
  deriving ToJson, Inhabited

private def blockChange (st : Export.Parse.State) (env : Kernel.Environment) (payload : Json)
    (key : String) (expected := "derived") (extra := "") : IO BlockVariant := do
  let line := (Json.mkObj [("inductive", payload)]).compress ++ "\n"
  let suffix := extra ++ line
  let mut localSt := st
  for part in suffix.splitOn "\n" do
    if part.isEmpty then continue
    let (_, next) ← StateT.run (Export.Parse.parseItem part) localSt
    localSt := next
  let some first := localSt.constOrder[0]? | throw <| IO.userError "empty inductive"
  let some (ConstantInfo.inductInfo x) := localSt.constMap[first]? | throw <| IO.userError "inductive head"
  let decl ← blockDecl localSt.constMap x
  let stage ← match env.addDeclCore 0 0 decl (cancelTk? := none) with
    | .ok generated =>
      let equal := localSt.constOrder.all fun n => (localSt.constMap[n]?).any fun c => agrees generated c
      pure (if equal then "accept" else "derived")
    | .error (.other msg) =>
      if msg.contains "non positive occurrence" then pure "positivity"
      else if msg.contains "universe level of type_of" then pure "universe"
      else if msg.contains "invalid return type" then pure "result"
      else if msg.contains "number of parameters" ||
          (msg.startsWith "invalid occurrence of datatype" && msg.contains "parameters and universe levels") then pure "parameters"
      else throw <| IO.userError s!"unexpected kernel error {x.name}/{key}: {msg}"
    | .error err => throw <| IO.userError (← err.toMessageData {} |>.toString)
  unless stage == expected do throw <| IO.userError s!"reference {x.name}/{key} {stage} expected {expected}"
  return ⟨key, suffix, stage⟩

private def variants (st : Export.Parse.State) (env : Kernel.Environment) (block : Json)
    (exprs : Array String) : IO (Array BlockVariant) := do
  let mut trials := #[← blockChange st env block "original" "accept"]
  let types : Array Json ← IO.ofExcept <| block.getObjValAs? _ "types"
  let sourceType ← IO.ofExcept <| types[0]!.getObjVal? "type"
  for group in ["types", "ctors", "recs"] do
    let rows : Array Json ← IO.ofExcept <| block.getObjValAs? _ group
    for i in [:rows.size] do
      let row := rows[i]!
      let set := fun (r : Json) => block.setObjValAs! group (rows.set! i r)
      let key := s!"{group}/{i}"
      let fields := match group with
        | "types" => ["isRec", "isReflexive", "numIndices", "numNested"]
        | "ctors" => ["cidx", "numFields", "numParams"]
        | _ => ["numParams", "numIndices", "numMotives", "numMinors", "k"]
      for k in fields do
        let val ← IO.ofExcept <| row.getObjVal? k
        let change ← match val with
          | .bool b => pure (toJson (!b))
          | _ => do pure (toJson ((← IO.ofExcept val.getNat?) + 1))
        trials := trials.push (← blockChange st env (set (row.setObjVal! k change)) s!"{key}/{k}")
      if group == "types" && i == 0 then
        let params : Nat ← IO.ofExcept <| row.getObjValAs? _ "numParams"
        let indices : Nat ← IO.ofExcept <| row.getObjValAs? _ "numIndices"
        let bad := row.setObjValAs! "numParams" (params + indices + 1)
        trials := trials.push (← blockChange st env (set bad) s!"{key}/numParams" "parameters")
      if group == "ctors" then
        let typ : Nat ← IO.ofExcept <| row.getObjValAs? _ "type"
        let id : Nat ← IO.ofExcept <| row.getObjValAs? _ "name"
        if st.nameMap[id]? == some `Blocks.Chain.next then
          let node ← IO.ofExcept <| Json.parse exprs[typ]!
          let binder ← IO.ofExcept <| node.getObjVal? "forallE"
          for (tag, domain) in [("positivity", toJson typ), ("universe", sourceType)] do
            let bad := binder.setObjVal! "type" domain
            let extra := (Json.mkObj [("ie", toJson exprs.size), ("forallE", bad)]).compress ++ "\n"
            let parent := set (row.setObjValAs! "type" exprs.size)
            trials := trials.push (← blockChange st env parent s!"{key}/{tag}" tag extra)
        let parent ← IO.ofExcept <| row.getObjVal? "induct"
        let some owner := types.find? (fun value => (value.getObjVal? "name").toOption == some parent)
          | throw <| IO.userError "ctor owner"
        let bad := row.setObjVal! "type" (← IO.ofExcept (owner.getObjVal? "type"))
        trials := trials.push (← blockChange st env (set bad) s!"{key}/result" "result")
        let self ← IO.ofExcept <| row.getObjVal? "name"
        trials := trials.push (← blockChange st env (set (row.setObjVal! "induct" self)) s!"{key}/induct")
      if group != "recs" then continue
      let ty : Nat ← IO.ofExcept <| row.getObjValAs? _ "type"
      let self : Nat ← IO.ofExcept <| row.getObjValAs? _ "name"
      let some raw := exprs[ty]? | throw <| IO.userError "recursor expression"
      let node ← IO.ofExcept <| Json.parse raw
      let binder ← IO.ofExcept <| node.getObjVal? "forallE"
      let old : Nat ← IO.ofExcept <| binder.getObjValAs? _ "name"
      let alias := binder.setObjValAs! "name" (if old == 0 then self else 0)
      let extra := (Json.mkObj [("ie", toJson exprs.size), ("forallE", alias)]).compress ++ "\n"
      trials := trials.push (← blockChange st env (set (row.setObjValAs! "type" exprs.size)) s!"{key}/alpha" "accept" extra)
      trials := trials.push (← blockChange st env (set (row.setObjVal! "type" sourceType)) s!"{key}/type")
      trials := trials.push (← blockChange st env (set (row.setObjValAs! "all" #[self])) s!"{key}/all")
      let rules : Array Json ← IO.ofExcept <| row.getObjValAs? _ "rules"
      if rules.size > 1 then
        let permuted := set (row.setObjValAs! "rules" rules.reverse)
        trials := trials.push (← blockChange st env permuted s!"{key}/order")
      for j in [:rules.size] do
        let rule := rules[j]!
        let nf : Nat ← IO.ofExcept <| rule.getObjValAs? _ "nfields"
        for (field, val) in [("nfields", nf + 1), ("ctor", self), ("rhs", ty)] do
          let modRules := rules.set! j (rule.setObjValAs! field val)
          let updated := set (row.setObjValAs! "rules" modRules)
          trials := trials.push (← blockChange st env updated s!"{key}/rules/{j}/{field}")
  return trials

private def blockOracle (path : String) : IO Unit := do
  let (_, st) ← IO.FS.withFile path .read fun h =>
    Export.Parse.M.run Export.Parse.parseFile (.ofHandle h)
  let data : Export.ExportedEnv := ⟨st.constMap, st.constOrder⟩
  unless data.constOrder.size == data.constMap.size do throw <| IO.userError "block declarations"
  let mut env := (← mkEmptyEnvironment).toKernelEnv
  let mut cursor := 0
  let state := { st with constMap := {}, constOrder := #[] }
  let file ← IO.FS.Handle.mk path .read
  let mut offset := 0
  let mut exprs := #[]
  let mut count := 0
  repeat
    let line ← file.getLine
    if line.isEmpty then break
    if line.startsWith "{\"inductive\":" then
      let block ← IO.ofExcept <| (← IO.ofExcept <| Json.parse line).getObjVal? "inductive"
      let ts : Array Json ← IO.ofExcept <| block.getObjValAs? _ "types"
      let name : Nat ← IO.ofExcept <| ts[0]!.getObjValAs? _ "name"
      let some label := st.nameMap[name]? | throw <| IO.userError "block name"
      let start := cursor
      while cursor < st.constOrder.size && st.constOrder[cursor]! != label do
        cursor := cursor + 1
      unless cursor < st.constOrder.size do throw <| IO.userError "block order"
      env ← ordered { data with constOrder := data.constOrder.extract start cursor } env false
      let trials ← variants state env block exprs
      unless trials[0]!.suffix == line do throw <| IO.userError "noncanonical export"
      IO.println (Json.mkObj [("name", toJson label.toString), ("offset", toJson offset),
        ("trials", toJson trials)]).compress
      count := count + ts.size
    else if line.contains "\"ie\":" then
      exprs := exprs.push line
    offset := offset + line.utf8ByteSize
  let _ ← ordered { data with constOrder := data.constOrder.extract cursor data.constOrder.size } env false
  let total := st.constMap.fold (fun n _ c => if c.isInductive then n+1 else n) 0
  unless count > 0 && total == count && exprs.size == st.exprMap.size do
    throw <| IO.userError s!"block coverage {count}/{total} expressions {exprs.size}/{st.exprMap.size}"

private structure ContextCase where
  target : String
  donor : String
  form : Nat
  tail : String
  deriving FromJson

private def contextOracle (path manifest : String) : IO Unit := do
  let (_, st) ← IO.FS.withFile path .read fun h =>
    Export.Parse.M.run Export.Parse.parseFile (.ofHandle h)
  let data : Export.ExportedEnv := ⟨st.constMap, st.constOrder⟩
  let trial := `bloodLeanPairTrial
  unless data.constMap.size == data.constOrder.size && !data.constMap.contains trial do
    throw <| IO.userError "context inventory"
  let env ← ordered data (← mkEmptyEnvironment).toKernelEnv false
  let tests : Array ContextCase ← IO.ofExcept <| (Json.parse (← IO.FS.readFile manifest)).bind fromJson?
  let mut verdicts := ""
  for c in tests do
    let some (.thmInfo t) := st.constMap[c.target.toName]? | throw <| IO.userError "context target"
    let some (.thmInfo d) := st.constMap[c.donor.toName]? | throw <| IO.userError "context donor"
    unless t.levelParams.isEmpty && d.levelParams.isEmpty && c.form ≤ 6 &&
        (c.form == 0 || t.name == d.name) do throw <| IO.userError "context domain"
    let mut ext := st
    for line in c.tail.splitOn "\n" do
      if !line.isEmpty then
        let (_, out) ← StateT.run (Export.Parse.parseItem line) ext
        ext := out
    let some (.thmInfo added) := ext.constMap[trial]? | throw <| IO.userError "context trial"
    let val := if c.form ≥ 5 then t.type else d.value
    let body := if c.form ≤ 2 then mkBVar 0 else d.value
    let expect := if c.form == 0 then d.value else if c.form % 2 == 1 then
        mkApp (mkLambda .anonymous .default t.type body) val
      else mkLet .anonymous t.type val body
    unless added.type == t.type && added.value == expect && added.levelParams.isEmpty &&
        added.all == [trial] && ext.constOrder.size == st.constOrder.size + 1 do
      throw <| IO.userError s!"context shape {c.target} {c.donor} {c.form}"
    let tag ← match env.addDeclCore 0 0 (.thmDecl added) (cancelTk? := none) with
      | .ok _ => pure '1'
      | .error (.declTypeMismatch ..) => pure '0'
      | .error (.appTypeMismatch ..) => pure 'A'
      | .error (.letTypeMismatch ..) => pure 'L'
      | .error ex => throw <| IO.userError (← ex.toMessageData {} |>.toString)
    verdicts := verdicts.push tag
  IO.println verdicts

def main (args : List String) : IO Unit := do
  if let ["--blocks", path] := args then return ← blockOracle path
  if let ["--contexts", path, manifest] := args then return ← contextOracle path manifest
  if let ["--pairs", path, manifest] := args then return ← pairOracle path manifest false
  if let ["--transfers", path, manifest] := args then return ← pairOracle path manifest true
  if let mode :: path :: names := args then
    if ["--environment", "--golden", "--witnesses", "--surface", "--library"].contains mode then
      let roots ← match mode, names with
        | "--surface", [file] => do
          let spec ← IO.ofExcept <| Json.parse (← IO.FS.readFile file)
          let names : Array String ← IO.ofExcept <| spec.getObjValAs? _ "roots"
          let ns := names.toList.map String.toName
          unless !ns.isEmpty && ns.eraseDups == ns do throw <| IO.userError "surface roots"
          pure ns
        | "--library", [file] => do
          let rows := (← IO.FS.readFile file).splitOn "\n" |>.dropLast
          if rows.isEmpty then throw <| IO.userError "library roots"
          pure (rows.map String.toName)
        | "--witnesses", _::_ => do
          let ns := names.map String.toName
          unless ns.eraseDups == ns do throw <| IO.userError "duplicate root"
          pure ns
        | "--environment", [] | "--golden", [] => pure []
        | _, _ => throw <| IO.userError "root list"
      let mutate := mode == "--witnesses" || mode == "--golden" || mode == "--surface"
      let data ← IO.FS.withFile path .read fun f => Export.parseStream (.ofHandle f)
      unless data.constMap.size == data.constOrder.size do throw <| IO.userError "duplicate"
      let _ ← check data roots true mutate
      let mut theorems := 0
      for (_, ci) in data.constMap do
        if ci.isTheorem then theorems := theorems + 1
      IO.println (Json.mkObj [("checked", toJson data.constMap.size), ("theorems", toJson theorems),
          ("mutants", toJson (if !mutate then 0 else if roots.isEmpty then theorems else roots.length))]).compress
      return
  let path :: count :: targets := args | throw <| IO.userError "file iterations roots"
  let some n := count.toNat? | throw <| IO.userError "iterations"
  let roots := targets.map String.toName
  if n == 0 || roots.isEmpty then throw <| IO.userError "need iterations and roots"
  let mut loads := #[]
  let mut direct := #[]
  let mut replay := #[]
  let mut checked := 0
  for i in [:n] do
    let t ← IO.monoNanosNow
    let data ← IO.FS.withFile path .read fun f => Export.parseStream (.ofHandle f)
    loads := loads.push ((← IO.monoNanosNow) - t)
    checked := data.constMap.size
    if i % 2 == 0 then
      direct := direct.push (← check data roots true)
      replay := replay.push (← check data roots false)
    else
      replay := replay.push (← check data roots false)
      direct := direct.push (← check data roots true)
  IO.println <| (Json.mkObj [("checked", toJson checked), ("load_ns", toJson loads),
    ("kernel_ns", toJson direct), ("replay_ns", toJson replay)]).compress
