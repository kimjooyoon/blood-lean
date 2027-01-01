import Export
open Lean

private def rootText (n : Name) : IO String := do
  let s := Name.toStringWithSep "." true n
  unless s.toName == n && !s.contains '\n' && !s.contains '\r' do
    throw <| IO.userError s!"name roundtrip {n}"
  return s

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
  IO.FS.withFile (report ++ ".roots") .write fun h => do
    for n in names do h.putStrLn (← rootText n)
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

private def quotation (k : Name) : Bool :=
  match k with
  | .str _ "quot" => true
  | _ => k == `Lean.Parser.Term.dynamicQuot || k == `Lean.Parser.Tactic.quotSeq

private partial def visitSyntax (s : Syntax) (kinds : NameSet) : NameSet :=
  let kinds := kinds.insert s.getKind
  if quotation s.getKind then kinds else s.getArgs.foldl (fun ks arg => visitSyntax arg ks) kinds

private structure WitnessMap where
  root : String
  mod : String
  fromLine : Nat
  fromCol : Nat
  toLine : Nat
  toCol : Nat
  idLine : Nat
  idCol : Nat
  idEndLine : Nat
  idEndCol : Nat
  deriving FromJson, ToJson, Inhabited

private def writeRange (h : IO.FS.Handle) (env : Environment) (n : Name) : IO Unit := do
  let some r := declRangeExt.find? (level := .exported) env n <|> declRangeExt.find? (level := .server) env n | return
  let some idx := env.getModuleIdxFor? n | throw <| IO.userError "origin"
  let m := env.header.moduleNames[idx.toNat]!
  let d : WitnessMap := ⟨← rootText n, m.toString, r.range.pos.line, r.range.pos.column, r.range.endPos.line,
    r.range.endPos.column, r.selectionRange.pos.line, r.selectionRange.pos.column,
    r.selectionRange.endPos.line, r.selectionRange.endPos.column⟩
  h.putStrLn (toJson d).compress

private def dumpRanges (path : String) : IO Unit := do
  let env ← importModules #[{module := `Init}, {module := `Std}, {module := `Lean}] {}
  let mut names := #[]
  for (n,c) in env.constants do
    if c.isTheorem then names := names.push n
  IO.println names.size
  names := names.qsort fun a b =>
    let x := (env.getModuleIdxFor? a).get!.toNat
    let y := (env.getModuleIdxFor? b).get!.toNat
    if x == y then Name.quickLt a b else x < y
  IO.FS.withFile path .write fun h => do
    for n in names do writeRange h env n

private structure SourceCase where
  root : String
  mod : String
  line : Nat
  bytes : Nat
  kinds : Array String
  deriving ToJson, FromJson

private def witness (env : Environment) (ctx : Parser.InputContext) (d : WitnessMap) : Except String Syntax := do
  let pos := ctx.fileMap.ofPosition ⟨d.fromLine, d.fromCol⟩
  let stop := ctx.fileMap.ofPosition ⟨d.toLine, d.toCol⟩
  let (cmd, st, log) := Parser.parseCommand ctx { env, options := {} } { pos, hasLeading := false } {}
  if st.recovering || log.hasErrors then throw "parser"
  unless cmd.getPos? == some pos && cmd.getTailPos? == some stop do throw "range"
  unless cmd.isOfKind ``Lean.Parser.Command.declaration && cmd[1].isOfKind ``Lean.Parser.Command.«theorem» do throw "form"
  let id := cmd[1][1][0]
  let a := ctx.fileMap.ofPosition ⟨d.idLine, d.idCol⟩
  let b := ctx.fileMap.ofPosition ⟨d.idEndLine, d.idEndCol⟩
  unless id.isIdent && id.getPos? == some a && id.getTailPos? == some b do throw "id"
  let written := id.getId
  let root := privateToUserName d.root.toName
  let same := if rootNamespace.isPrefixOf written then
    written.replacePrefix rootNamespace .anonymous == root
  else written.isSuffixOf root
  unless same do throw "name"
  return cmd

private def scanSources (file : String) : IO Unit := do
  let sys ← findSysroot
  unsafe enableInitializersExecution
  let env ← importModules #[{module := `Init}] {} (loadExts := true)
  let mut registered : NameSet := {}
  for cat in [`command, `term, `tactic] do
    let some spec := Parser.getParserCategory? env cat | throw <| IO.userError "category"
    registered := spec.kinds.foldl (fun old k _ => old.insert k) registered
  let baseline ← IO.ofExcept <| Json.parse (← IO.FS.readFile "tests/fixtures/syntax.json")
  let direct : Array String ← IO.ofExcept <| fromJson? baseline
  let rows ← IO.FS.Handle.mk file .read
  let mut current := ""
  let mut ctx := Parser.mkInputContext "" ""
  let mut seen : NameSet := {}
  let mut extra : NameSet := {}
  let mut counts : Std.HashMap String Nat := {}
  let mut groups : Std.HashMap (List String) SourceCase := {}
  let mut total := 0
  repeat
    let line ← rows.getLine
    if line.isEmpty then break
    total := total + 1
    let d : WitnessMap ← IO.ofExcept <| (Json.parse line).bind fromJson?
    if current != d.mod then
      current := d.mod
      unless [`Init, `Std, `Lean].contains d.mod.toName.getRoot && !d.mod.contains '/' do
        throw <| IO.userError "module path"
      let path := modToFilePath (sys / "src" / "lean") d.mod.toName "lean"
      ctx := Parser.mkInputContext (← IO.FS.readFile path) path.toString
    match witness env ctx d with
    | .error reason => counts := counts.insert reason (counts.getD reason 0 + 1)
    | .ok cmd =>
      counts := counts.insert "linked" (counts.getD "linked" 0 + 1)
      let mut hits := #[]
      for k in (visitSyntax cmd {}).toList do
        unless registered.contains k do continue
        seen := seen.insert k
        if direct.contains k.toString then continue
        extra := extra.insert k
        hits := hits.push k.toString
      if hits.isEmpty then continue
      let kinds := hits.qsort (· < ·)
      let bytes := cmd.getTailPos?.get!.byteIdx - cmd.getPos?.get!.byteIdx
      if let some old := groups[kinds.toList]? then
        if old.bytes < bytes || old.bytes == bytes && old.root <= d.root then continue
      groups := groups.insert kinds.toList ⟨d.root, d.mod, d.fromLine, bytes, kinds⟩
  let cases := (groups.toArray.map (·.2)).qsort (·.root < ·.root)
  let stats := ["parser", "range", "form", "id", "name", "linked"].map fun k => (k, toJson (counts.getD k 0))
  let info := Json.mkObj <| stats ++ [("ranged", toJson total), ("seen", toJson seen.toList.length),
    ("direct", toJson direct.size), ("extra", toJson extra.toList.length),
    ("registered", toJson registered.toList.length), ("patterns", toJson cases.size)]
  IO.println (Json.mkObj [("stats", info), ("cases", toJson cases)]).compress

private def smallExport (env : Environment) (work : M Unit) : IO Unit := do
  let state : State := {
    visitedExprs := Std.HashMap.emptyWithCapacity 32768
    visitedNames := (Std.HashMap.emptyWithCapacity 4096).insert .anonymous 0
    noMDataExprs := Std.HashMap.emptyWithCapacity 4096 }
  StateT.run' (ReaderT.run work { env }) state

private def exportCases (file : String) : IO Unit := do
  let spec ← IO.ofExcept <| Json.parse (← IO.FS.readFile file)
  let cases : Array SourceCase ← IO.ofExcept <| spec.getObjValAs? _ "selected"
  if cases.isEmpty then throw <| IO.userError "empty selection"
  let mods := (cases.toList.map (·.mod.toName)).eraseDups
  for m in mods do
    unless [`Init, `Std, `Lean].contains m.getRoot do throw <| IO.userError "module"
  let env ← importModules (mods.toArray.map fun m => { module := m }) {}
  smallExport env do
    initState env
    dumpMetadata
    for c in cases do
      let n := c.root.toName
      let some r := declRangeExt.find? (level := .exported) env n <|> declRangeExt.find? (level := .server) env n
        | throw <| IO.userError "missing source"
      unless (env.find? n).any (·.isTheorem) && r.range.pos.line == c.line &&
          env.getModuleIdxFor? n == env.getModuleIdx? c.mod.toName do throw <| IO.userError s!"origin {n}"
      dumpConstant n
      unless (← get).visitedConstants.contains n do throw <| IO.userError s!"omitted {n}"

private partial def theoremNames (s : Syntax) (ns : Array Name) (mod : Name := `Golden) : Array Name :=
  if quotation s.getKind then ns
  else if s.isOfKind ``Lean.Parser.Command.«theorem» then
    ns.push (mod ++ s[1][0].getId)
  else s.getArgs.foldl (fun a arg => theoremNames arg a mod) ns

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
    (cmds : Array Syntax) (roots : Array Name) (ctx : Parser.InputContext) : IO Json := do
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
  unless required.toList.eraseDups.length == required.size do throw <| IO.userError "duplicate syntax"
  for k in required do
    unless actual.contains k do throw <| IO.userError s!"lost syntax {k}"
  let mut witnesses := #[]
  let mut anchors := #[]
  let mut linked : NameSet := {}
  for cmd in cmds do
    let ns := theoremNames cmd #[]
    if ns.isEmpty then
      let some pos := cmd.getPos? | continue
      let keys := (visitSyntax cmd {}).toList.filter (registered.contains ·)
      if !keys.isEmpty then
        anchors := anchors.push <| Json.mkObj [("command", toJson cmd.getKind.toString),
          ("line", toJson (ctx.fileMap.toPosition pos).line), ("kinds", toJson (keys.map Name.toString))]
      continue
    let some n := ns[0]? | throw <| IO.userError "empty"
    unless ns.size == 1 && roots.contains n && !linked.contains n do
      throw <| IO.userError s!"unmatched theorem {n}"
    linked := linked.insert n
    let ks := (visitSyntax cmd {}).toList.filter (registered.contains ·)
    let ks := (ks.toArray.qsort Name.quickLt).map Name.toString
    witnesses := witnesses.push <| Json.mkObj [("root", toJson n.toString), ("kinds", toJson ks)]
  unless linked.toList.length == roots.size do throw <| IO.userError "missing link"
  IO.FS.writeFile (dir / "commands.json") ((Json.arr anchors).compress ++ "\n")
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

private structure Control where
  kind : String
  phase : String
  source : String
  expect : String
  deriving FromJson, ToJson

private def controls (dir : System.FilePath) (only : String) : IO Unit := do
  unsafe enableInitializersExecution
  let init := Parser.mkInputContext "" "Control.lean"
  let (head, _, msgs) ← Parser.parseHeader init
  let (base, msgs) ← Elab.processHeader head {} msgs init (mainModule := `Control)
  if msgs.hasErrors then throw <| IO.userError "control imports"
  let mut registered : Std.HashMap String Name := {}
  for cat in [`command, `term, `tactic] do
    let some spec := Parser.getParserCategory? base cat | throw <| IO.userError "category"
    registered := spec.kinds.foldl (fun acc k _ => acc.insert k.toString cat) registered
  let mut seen : Std.HashSet String := {}
  let mut checked := #[]
  let cases ← IO.FS.lines "tests/fixtures/diagnostics.ndjson"
  for line in cases ++ (← IO.FS.lines "tests/fixtures/parser.ndjson") do
    let c : Control ← IO.ofExcept <| (Json.parse line).bind fromJson?
    if !only.isEmpty && only != c.kind then continue
    let some cat := registered[c.kind]? | throw <| IO.userError s!"not registered {c.kind}"
    unless !seen.contains c.kind && !c.expect.isEmpty do
      throw <| IO.userError s!"control inventory {c.kind}"
    seen := seen.insert c.kind
    checked := checked.push c
    if c.phase == "parse_error" then
      let .error reason := Parser.runParserCategory base cat c.source | throw <| IO.userError s!"accepted {c.kind}"
      unless reason.endsWith c.expect do throw <| IO.userError s!"mismatch {c.kind} {reason}"
      continue
    if ["lexical", "grammar", "quotation", "normalized"].contains c.phase then
      let token ← IO.ofExcept <| Parser.runParserCategory base cat c.source
      unless token.getPos? == some 0 && token.getTailPos? == some c.source.rawEndPos do
        throw <| IO.userError s!"incomplete parse {c.kind}"
      if c.phase == "quotation" then
        let child := token[0].getKind
        let decl := c.kind.toName
        let some ci := base.find? decl | throw <| IO.userError s!"parser {decl}"
        unless ci.type.isConstOf `Lean.ParserDescr do throw <| IO.userError s!"descriptor {decl}"
        let desc ← IO.ofExcept <| unsafe base.evalConst ParserDescr {} decl
        let .node outer _ (.node inner _ _) := desc | throw <| IO.userError s!"quotation shape {decl}"
        unless token.isOfKind outer && child == inner && child.toString == c.expect do
          throw <| IO.userError s!"quotation {decl} {inner} {child}"
      else
        unless token.getKind.toString == c.expect && (c.phase == "grammar") == (c.kind == c.expect) do
          throw <| IO.userError s!"token {c.kind} {token.getKind}"
      if let .ok _ := Parser.runParserCategory base cat (c.source ++ "\n)") then
        throw <| IO.userError s!"trailing input {c.kind}"
      continue
    let ctx := Parser.mkInputContext c.source "Control.lean"
    let (_, start, header) ← Parser.parseHeader ctx
    let (cmd, state, parserLog) := Parser.parseCommand ctx { env := base, options := {} } start header
    unless !state.recovering && !parserLog.hasErrors && cmd.getPos? == some 0 &&
        cmd.getTailPos? == some c.source.rawEndPos && (visitSyntax cmd {}).toList.any (·.toString == c.kind) do
      throw <| IO.userError s!"control syntax {c.kind}"
    let opts := ({} : Options).setBool `warningAsError (c.phase != "axiom")
    let st ← Elab.IO.processCommands ctx start (Elab.Command.mkState base msgs opts)
    let errors := st.commandState.messages.toList.filter (·.severity == .error)
    if c.phase == "axiom" then
      let env := st.commandState.env
      unless errors.isEmpty && (env.find? `Probe).any (·.isTheorem) do throw <| IO.userError s!"control theorem {c.kind}"
      IO.FS.withFile (dir / (c.kind ++ ".ndjson")) .write fun h =>
        IO.withStdout (.ofHandle h) <| smallExport env do
          initState env
          dumpMetadata
          dumpConstant `Probe
    else
      let [err] := errors | throw <| IO.userError s!"control error count {c.kind} {errors.length}"
      let message ← err.data.toString
      unless message.startsWith c.expect do throw <| IO.userError s!"control {c.kind} {message}"
  if checked.isEmpty then throw <| IO.userError "no control"
  IO.println (toJson checked).compress

private def surface (dir : System.FilePath) (env : Environment) (cmds : Array Syntax)
    (ctx : Parser.InputContext) (msgs : MessageLog) : IO Unit := do
  let mut roots := #[]
  let mut rows := #[]
  for cmd in cmds do
    let some pos := cmd.getPos? | continue
    let line := (ctx.fileMap.toPosition pos).line
    let names := theoremNames cmd #[] `Surface
    if names.size > 1 then throw <| IO.userError s!"compound proof {line}"
    let root ← if let some n := names[0]? then do
        unless (env.find? n).any (·.isTheorem) do throw <| IO.userError s!"missing {n}"
        pure n.toString
      else pure ""
    roots := roots ++ names
    let kinds := (visitSyntax cmd {}).toList.toArray.qsort Name.quickLt
    let keys := kinds.map Name.toString
    let mut alternatives := #[]
    if !root.isEmpty then
      for parser in kinds do
        if let some t := Parser.Tactic.Doc.alternativeOfTactic env parser then
          unless (env.getModuleIdxFor? parser).isSome && Parser.Tactic.Doc.isTactic env parser &&
              Parser.Tactic.Doc.isTactic env t do throw <| IO.userError s!"tactic metadata {parser}"
          alternatives := alternatives.push <| Json.mkObj [
            ("parser", toJson parser.toString), ("kind", toJson t.toString)]
    let mut outputs := #[]
    if root.isEmpty then
      for m in msgs.toList do
        if m.pos.line == line && m.severity == .information then
          let txt := (← m.data.toString).trimAscii.toString
          outputs := outputs.push ((txt.splitOn "\n").headD "")
    rows := rows.push <| Json.mkObj [("root", toJson root), ("line", toJson line),
      ("command", toJson cmd.getKind.toString), ("kinds", toJson keys), ("outputs", toJson outputs),
      ("alternatives", Json.arr alternatives)]
  unless !roots.isEmpty && roots.toList.eraseDups.length == roots.size do throw <| IO.userError "surface roots"
  let index := Json.mkObj [("lean", toJson versionString), ("roots", toJson (roots.map Name.toString)),
    ("rows", Json.arr rows)]
  IO.FS.writeFile (dir / "index.json") (index.compress ++ "\n")
  smallExport env do
    initState env
    dumpMetadata
    for n in roots do dumpConstant n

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
  if mod == `Surface then
    if let some dir := target then return ← surface dir env st.commands ctx st.commandState.messages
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
  let grammar ← inventory base syntaxKinds dir st.commands names ctx
  let report := Json.mkObj [("lean", toJson versionString), ("forms", toJson forms),
    ("grammar", grammar), ("roots", toJson (names.map Name.toString))]
  IO.FS.writeFile (dir / "index.json") (report.compress ++ "\n")
  smallExport env do
    initState env ["--export-mdata"]
    dumpMetadata
    for n in names do dumpConstant n

def main (args : List String) : IO Unit := do
  initSearchPath (← findSysroot)
  if let ["--ranges", file] := args then return ← dumpRanges file
  if let ["--scan", file] := args then return ← scanSources file
  if let ["--witnesses", file] := args then return ← exportCases file
  if let ["--controls", dir, query] := args then return ← controls dir query
  if let ["--surface", dir] := args then return ← exampleSource "tests/Surface.lean" `Surface (some dir)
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
  smallExport env do
    initState env
    dumpMetadata
    for name in names do
      modify (fun st => { st with noMDataExprs := {} })
      dumpConstant name
