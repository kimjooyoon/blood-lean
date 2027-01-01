import Export
open Lean

private def library (owner : Name) (report : String) : IO Unit := do
  unless [`Init, `Std, `Lean].contains owner do throw <| IO.userError "library"
  let env ← importModules #[{module := `Init}, {module := `Std}, {module := `Lean}] {}
  let mods := env.header.moduleNames
  let mut roots := #[]
  let mut used : Std.HashSet Nat := {}
  for (n, c) in env.constants do
    unless c.isTheorem do continue
    let some idx := env.getModuleIdxFor? n | throw <| IO.userError s!"origin {n}"
    if (mods[idx.toNat]!).getRoot == owner then
      roots := roots.push n
      used := used.insert idx.toNat
  let names := roots.qsort Name.quickLt
  M.run env do
    initState env
    dumpMetadata
    for n in names do dumpConstant n
    let state ← get
    for n in names do
      unless state.visitedConstants.contains n do throw <| IO.userError s!"omitted {n}"
    let mut thms := 0
    let mut axioms := #[]
    let seen : Std.HashSet Name := state.visitedConstants
    for n in seen do
      let some ci := env.find? n | throw <| IO.userError s!"missing {n}"
      if ci.isTheorem then thms := thms + 1
      if ci.isAxiom then axioms := axioms.push n.toString
    let json := Json.mkObj [("owner", toJson owner.toString), ("roots", toJson names.size),
      ("modules", toJson used.size), ("checked", toJson seen.size),
      ("theorems", toJson thms), ("axioms", toJson (axioms.qsort (· < ·)))]
    IO.FS.writeFile report (json.compress ++ "\n")

private partial def visitSyntax (s : Syntax) (kinds : NameSet) : NameSet :=
  s.getArgs.foldl (fun ks arg => visitSyntax arg ks) (kinds.insert s.getKind)

private partial def theoremNames (s : Syntax) (ns : Array Name) : Array Name :=
  if s.isOfKind ``Lean.Parser.Command.«theorem» then
    ns.push (`Golden ++ s[1][0].getId)
  else s.getArgs.foldl (fun a arg => theoremNames arg a) ns

private def dispatch (env : Environment) (cat k : Name) : String × List Name := Id.run do
  let macros := (Elab.macroAttribute.getEntries env k).map (·.declName)
  let elaborators := match cat with
    | `term => (Elab.Term.termElabAttribute.getEntries env k).map (·.declName)
    | `command => (Elab.Command.commandElabAttribute.getEntries env k).map (·.declName)
    | _ => (Elab.Tactic.tacticElabAttribute.getEntries env k).map (·.declName)
  let group := match macros.isEmpty, elaborators.isEmpty with
    | true, true => "other"
    | false, true => "macro"
    | true, false => "elab"
    | false, false => "both"
  return (group, macros ++ elaborators)

private def inventory (env : Environment) (seen : NameSet) (dir : System.FilePath)
    (cmds : Array Syntax) (roots : Array Name) : IO Json := do
  let mut cats := #[]
  let mut visited : NameSet := {}
  let mut registered : NameSet := {}
  let mut routes := #[]
  for cat in [`command, `term, `tactic] do
    let some spec := Parser.getParserCategory? env cat | throw <| IO.userError s!"category {cat}"
    let kinds := spec.kinds.foldl (fun ks k _ => ks.push k) (#[] : Array Name)
    let hit := kinds.filter (seen.contains ·)
    for k in kinds do registered := registered.insert k
    for k in hit do visited := visited.insert k
    let mut rows := #[]
    for k in kinds.qsort Name.quickLt do
      let (route, ds) := dispatch env cat k
      let used := seen.contains k
      routes := routes.push (route, used)
      rows := rows.push (Json.mkObj [("kind", toJson k.toString), ("seen", toJson used),
        ("route", toJson route), ("handlers", toJson (ds.map Name.toString))]).compress
    IO.FS.writeFile (dir / s!"{cat}.ndjson") (String.intercalate "\n" rows.toList ++ "\n")
    cats := cats.push <| Json.mkObj [("category", toJson cat.toString),
      ("seen", toJson hit.size), ("registered", toJson kinds.size)]
  let baseline ← IO.ofExcept <| Json.parse (← IO.FS.readFile "tests/fixtures/syntax.json")
  let required : Array String ← IO.ofExcept <| fromJson? baseline
  let actual := visited.toList.map Name.toString
  for k in required do
    unless actual.contains k do throw <| IO.userError s!"lost syntax {k}"
  let mut witnesses := #[]
  let mut linked : NameSet := {}
  for cmd in cmds do
    let ns := theoremNames cmd #[]
    if ns.isEmpty then continue
    let some n := ns[0]? | throw <| IO.userError "empty"
    unless ns.size == 1 && roots.contains n && !linked.contains n do
      throw <| IO.userError s!"unmatched theorem {n}"
    linked := linked.insert n
    let ks := (visitSyntax cmd {}).toList.filter (registered.contains ·)
    let ks := (ks.toArray.qsort Name.quickLt).map Name.toString
    witnesses := witnesses.push <| Json.mkObj [("root", toJson n.toString), ("kinds", toJson ks)]
  unless linked.toList.length == roots.size do throw <| IO.userError "missing link"
  IO.FS.writeFile (dir / "witnesses.json") ((Json.arr witnesses).compress ++ "\n")
  let groups := #["macro", "elab", "both", "other"].map fun route =>
    let rs := routes.filter (·.1 == route)
    Json.mkObj [("route", toJson route), ("registered", toJson rs.size), ("seen", toJson (rs.filter (·.2)).size)]
  return Json.mkObj [("categories", .arr cats), ("routes", .arr groups), ("seen", toJson visited.toList.length),
    ("registered", toJson registered.toList.length)]

private def kernelKinds : IO (Array String) := do
  let sys ← importModules #[{module := `Lean}] {}
  let mut kinds := #[]
  for name in [`Lean.Expr, `Lean.Level, `Lean.Literal, `Lean.ConstantInfo, `Lean.BinderInfo,
               `Lean.QuotKind, `Lean.Name, `Lean.ReducibilityHints, `Lean.DefinitionSafety] do
    let some (.inductInfo d) := sys.find? name | throw <| IO.userError s!"missing {name}"
    for n in d.ctors do kinds := kinds.push n.toString
  return kinds

private def exampleSource (path : String) (mod : Name) (target : Option System.FilePath) : IO Unit := do
  let ctx := Parser.mkInputContext (← IO.FS.readFile path) path
  let opts := ({} : Options).setBool `warningAsError target.isSome
  unsafe enableInitializersExecution
  let (head, state, msgs) ← Parser.parseHeader ctx
  let (base, msgs) ← Elab.processHeader head opts msgs ctx (mainModule := mod)
  let st ← Elab.IO.processCommands ctx state (Elab.Command.mkState base msgs opts)
  if st.commandState.messages.hasErrors then
    for m in st.commandState.messages.toList do IO.eprintln (← m.toString)
    throw <| IO.userError "source elaboration"
  let env := st.commandState.env
  let syntaxKinds := st.commands.foldl (fun ks s => visitSyntax s ks) ({} : NameSet)
  let explicitRoots := if target.isSome then st.commands.foldl (fun ns s => theoremNames s ns) #[] else #[]
  let mut roots := #[]
  for (n, c) in env.constants.map₂ do
    if c.isTheorem && (n.getPrefix == mod || explicitRoots.contains n) then roots := roots.push n
  let names := roots.qsort Name.quickLt
  if names.isEmpty then throw <| IO.userError "no roots"
  let some dir := target | do
    let mut kinds : NameSet := {}
    for cat in [`command, `term, `tactic] do
      let some spec := Parser.getParserCategory? base cat | throw <| IO.userError "category"
      let ns := spec.kinds.foldl (fun ks k _ => ks.push k) (#[] : Array Name)
      for n in ns do
        if syntaxKinds.contains n then kinds := kinds.insert n
    IO.println (Json.mkObj [("kinds", toJson (kinds.toList.map Name.toString)),
      ("roots", toJson (names.map Name.toString))]).compress
    return
  let forms ← kernelKinds
  let grammar ← inventory base syntaxKinds dir st.commands names
  let report := Json.mkObj [("lean", toJson versionString), ("forms", toJson forms),
    ("grammar", grammar), ("roots", toJson (names.map Name.toString))]
  IO.FS.writeFile (dir / "index.json") (report.compress ++ "\n")
  M.run env do
    initState env ["--export-mdata"]
    dumpMetadata
    for n in names do dumpConstant n

def main (args : List String) : IO Unit := do
  initSearchPath (← findSysroot)
  if let ["--golden", dir] := args then return ← exampleSource "tests/Golden.lean" `Golden (some dir)
  if let ["--usage", mod, path] := args then return ← exampleSource path mod.toName none
  if let ["--library", owner, report] := args then return ← library owner.toName report
  let module :: roots := args | throw <| IO.userError "missing module"
  if roots.isEmpty then throw <| IO.userError "missing theorem"
  let mod := module.toName
  let env ← importModules #[{ module := mod }] {}
  let some idx := env.getModuleIdx? mod | throw <| IO.userError "module missing"
  let names ← roots.mapM fun s => do
    let n := s.toName
    unless env.getModuleIdxFor? n == some idx && (env.find? n).any (·.isTheorem) do
      throw <| IO.userError s!"expected a theorem declared in {mod}: {s}"
    pure n
  M.run env do
    initState env
    dumpMetadata
    for name in names do
      modify (fun st => { st with noMDataExprs := {} })
      dumpConstant name
