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

private partial def visitSyntax (s : Syntax) (kinds : NameSet) (idents := false) : NameSet :=
  match s with
  | .node _ k args =>
    let kinds := kinds.insert k
    if quotation k then kinds else args.foldl (fun ks arg => visitSyntax arg ks idents) kinds
  | .ident .. => if idents then kinds.insert identKind else kinds
  | _ => kinds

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
  for (_, spec) in (Parser.parserExtension.getState env).categories.toList do
    registered := spec.kinds.foldl (fun old k _ => old.insert k) registered
  let baseline ← IO.ofExcept <| Json.parse (← IO.FS.readFile ".build/golden/usage.json")
  let items : Array Json ← IO.ofExcept <| baseline.getObjValAs? _ "kinds"
  let mut direct : Std.HashSet String := {}
  for item in items do
    let kind : String ← IO.ofExcept <| item.getObjValAs? _ "kind"
    direct := direct.insert kind
  unless direct.size == items.size do throw <| IO.userError "duplicate usage"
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

private def categoryUsage (env : Environment) (seen : NameSet) (names : Array Name) : Json := Id.run do
  let cats := (Parser.parserExtension.getState env).categories.toList.toArray
  let mut count := 0
  let mut hits := #[]
  for (cat, spec) in cats.qsort (fun x y => x.1.toString < y.1.toString) do
    let kinds := spec.kinds.foldl (fun a k _ => a.push k) (#[] : Array Name)
    count := count + kinds.size
    for k in kinds.qsort Name.quickLt do
      if seen.contains k then
        hits := hits.push (Json.mkObj [("category", toJson cat.toString), ("kind", toJson k.toString)])
  return Json.mkObj [("categories", toJson cats.size), ("registered", toJson count),
    ("kinds", .arr hits), ("roots", toJson (names.map Name.toString))]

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
  let mut extraKinds : NameSet := {}
  for (cat, spec) in (Parser.parserExtension.getState env).categories.toList do
    if ![`command, `term, `tactic].contains cat then
      extraKinds := spec.kinds.foldl (fun a k _ => a.insert k) extraKinds
  let mut witnesses := #[]
  let mut anchors := #[]
  let mut linked : NameSet := {}
  for cmd in cmds do
    let ns := theoremNames cmd #[]
    let used := (visitSyntax cmd {}).toList
    let extra := (used.filter (extraKinds.contains ·)).map Name.toString
    if ns.isEmpty then
      let some pos := cmd.getPos? | continue
      let keys := used.filter (registered.contains ·)
      if !keys.isEmpty || !extra.isEmpty then
        anchors := anchors.push <| Json.mkObj [("command", toJson cmd.getKind.toString),
          ("line", toJson (ctx.fileMap.toPosition pos).line), ("kinds", toJson (keys.map Name.toString)), ("extra", toJson extra)]
      continue
    let some n := ns[0]? | throw <| IO.userError "empty"
    unless ns.size == 1 && roots.contains n && !linked.contains n do
      throw <| IO.userError s!"unmatched theorem {n}"
    linked := linked.insert n
    let ks := used.filter (registered.contains ·)
    let ks := (ks.toArray.qsort Name.quickLt).map Name.toString
    witnesses := witnesses.push <| Json.mkObj [("root", toJson n.toString), ("kinds", toJson ks), ("extra", toJson extra)]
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

private def controlRows (steps : Bool) : IO (Array Control) := do
  let cases ← if steps then IO.FS.lines "tests/fixtures/step_controls.ndjson" else do
    let diagnostics ← IO.FS.lines "tests/fixtures/diagnostics.ndjson"
    pure (diagnostics ++ (← IO.FS.lines "tests/fixtures/parser.ndjson"))
  cases.mapM fun line => IO.ofExcept <| (Json.parse line).bind fromJson?

private partial def matchesForm (ctx : Parser.InputContext) (s : Syntax) (c : Control) : Bool := Id.run do
  if c.expect == "ident" && s.getKind == identKind && !s.isIdent then return false
  let quoted := quotation s.getKind
  let tag := if c.phase == "quotation" then s[0].getKind else s.getKind
  if quoted == (c.phase == "quotation") && tag.toString == c.expect then
    if let some a := s.getPos? then
      if let some b := s.getTailPos? then
        if String.Pos.Raw.extract ctx.inputString a b == c.source then return true
  return !quoted && s.getArgs.any (matchesForm ctx · c)

private def stableOutput (cmd : Syntax) (text : String) : IO String := do
  let line := (text.splitOn "\n").headD ""
  if cmd.isOfKind `Lean.Parser.timeCmd then
    unless line.startsWith "time: " && line.endsWith "ms" &&
        ((line.drop 6).dropEnd 2).toString.toNat?.isSome do throw <| IO.userError "time output"
    return "time: <ms>"
  if cmd.isOfKind `Lean.infoTreesCmd && line.startsWith "• [Command] @" then
    unless line.endsWith " @ Lean.Elab.Command.elabCheck" do throw <| IO.userError "info tree"
    return "Lean.Elab.Command.elabCheck"
  return line

private def certificate (dir : System.FilePath) (grind : Bool) : IO Unit := do
  let some c := (← controlRows false).find? (·.kind == "Lean.Parser.Tactic.bvCheck")
    | throw <| IO.userError "missing bvCheck"
  let kind := if grind then "Lean.Parser.Tactic.Grind.bvCheck" else c.kind
  let src := if grind then c.source.replace "by bv_check" "by grind => bv_check" else c.source
  let source := "import Std.Tactic.BVDecide\n" ++ src
  let ctx := Parser.mkInputContext source (dir / "Carry.lean").toString
  unsafe enableInitializersExecution
  let (head, start, log) ← Parser.parseHeader ctx
  let (base, msgs) ← Elab.processHeader head {} log ctx (mainModule := `Carry)
  if msgs.hasErrors then throw <| IO.userError "bvCheck import"
  let proof ← IO.FS.readFile "tests/fixtures/adder.lrat"
  let invalid := proof.replace "95 0 94 93 62 0\n" "95 0 94 0\n"
  unless proof != invalid do throw <| IO.userError "certificate mutation"
  for bad in [true, false] do
    IO.FS.writeFile (dir / "adder.lrat") (if bad then invalid else proof)
    let st ← Elab.IO.processCommands ctx start (Elab.Command.mkState base msgs {})
    let errors := st.commandState.messages.toList.filter (·.severity == .error)
    let env := st.commandState.env
    unless st.commands.any (fun cmd => (visitSyntax cmd {}).toList.any (·.toString == kind)) do
      throw <| IO.userError "bvCheck parser"
    if bad then
      let [err] := errors | throw <| IO.userError s!"bvCheck error count {errors.length}"
      unless (← err.data.toString).startsWith "Tactic `bv_decide` failed: The LRAT certificate could not be verified" do
        throw <| IO.userError (← err.toString)
    else
      for err in errors do IO.eprintln (← err.toString)
      unless errors.isEmpty && (env.find? `Probe).any (·.isTheorem) do
        throw <| IO.userError "bvCheck theorem"
      IO.FS.withFile (dir / "certificate.ndjson") .write fun h =>
        IO.withStdout (.ofHandle h) <| smallExport env do
          initState env
          dumpMetadata
          dumpConstant `Probe

private def controls (dir : System.FilePath) (only : String) (steps : Bool) : IO Unit := do
  unsafe enableInitializersExecution
  let init := Parser.mkInputContext "" "Control.lean"
  let (head, _, msgs) ← Parser.parseHeader init
  let (base, msgs) ← Elab.processHeader head {} msgs init (mainModule := `Control)
  if msgs.hasErrors then throw <| IO.userError "control imports"
  let mut registered : Std.HashMap String Name := {}
  for (cat, spec) in (Parser.parserExtension.getState base).categories.toList do
    registered := spec.kinds.foldl (fun acc k _ => acc.insert k.toString cat) registered
  let mut seen : Std.HashSet String := {}
  let mut checked := #[]
  for c in ← controlRows steps do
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
    if ["boundary","effect"].contains c.phase then
      let tok ← IO.ofExcept <| Parser.runParserCategory base cat c.source
      unless cat == `command && tok.getKind.toString == c.kind && tok.getPos? == some 0 &&
          tok.getTailPos? == some c.source.rawEndPos do throw <| IO.userError s!"command syntax {c.kind}"
      if let .ok _ := Parser.runParserCategory base cat (c.source ++ "\n)") then
        throw <| IO.userError s!"trailing command {c.kind}"
      let terminal := tok.isOfKind `Lean.Parser.Command.exit
      let extra := if terminal then "\ntheorem AfterExit : True := True.intro" else ""
      let ctx := Parser.mkInputContext (c.source ++ extra) "Boundary.lean"
      let (out, st) ← IO.FS.withIsolatedStreams <|
        Elab.IO.processCommands ctx {} (Elab.Command.mkState base msgs {})
      let logs := st.commandState.messages.toList
      if c.phase == "boundary" then
        let [err] := logs.filter (·.severity == .error)
          | throw <| IO.userError s!"expected error {c.kind} {logs.length}"
        let message ← err.data.toString
        unless message.startsWith c.expect do throw <| IO.userError s!"command {c.kind} {message}"
      else if terminal then
        let [msg] := logs | throw <| IO.userError "exit message"
        unless msg.severity == .warning && (← msg.data.toString) == c.expect &&
            st.commands.size == 1 && !st.commandState.env.contains `AfterExit do
          throw <| IO.userError "exit control"
      else if tok.isOfKind `Lean.Parser.Command.init_quot then
        let names := [`Quot, `Quot.mk, `Quot.lift, `Quot.ind]
        unless logs.isEmpty && String.intercalate "," (names.map Name.toString) == c.expect do
          throw <| IO.userError "quotient effect"
        let added ← st.commandState.env.getLocalConstantInfos
        unless (← base.getLocalConstantInfos).isEmpty && added.toList.map (·.name) == names do
          throw <| IO.userError "quotient declarations"
        for name in names do
          let some (.quotInfo _) := st.commandState.env.toKernelEnv.find? name
            | throw <| IO.userError s!"quotient {name}"
      else
        let [msg] := logs | throw <| IO.userError s!"dump messages {logs.length}"
        let text ← msg.data.toString
        unless tok.isOfKind `Lean.Parser.Command.dumpAsyncEnvState && msg.severity == .information &&
            out.isEmpty && text.startsWith c.expect && text.contains "asyncConsts:" &&
            text.contains "base.private.constants.map₂:" do throw <| IO.userError s!"dump control {text}"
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
  let cases ← controlRows false
  let mut generated := #[]
  for (n, ci) in env.constants.map₂ do
    if ci.isTheorem && [`Surface.Unsigned.UInt8, `Surface.Signed.Int8].contains n.getPrefix then
      let some r := declRangeExt.find? (level := .server) env n <|> declRangeExt.find? (level := .exported) env n
        | throw <| IO.userError s!"generated source {n}"
      generated := generated.push (n, r.range.pos.line)
  generated := generated.qsort (fun a b => Name.quickLt a.1 b.1)
  let mut warned := #[]
  let mut linked := 0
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
    let kinds := (visitSyntax cmd {} true).toList.toArray.qsort Name.quickLt
    let keys := kinds.map Name.toString
    let generatedHere := (generated.filter (·.2 == line)).map (·.1.toString)
    linked := linked + generatedHere.size
    let mut forms := #[]
    for c in cases do
      if (["lexical", "normalized"].contains c.phase && !root.isEmpty) ||
          (c.phase == "quotation" && cmd.isOfKind `Lean.runCmd) then
        if matchesForm ctx cmd c then forms := forms.push c.kind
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
          outputs := outputs.push (← stableOutput cmd (← m.data.toString).trimAscii.toString)
    else
      let stop := (ctx.fileMap.toPosition (cmd.getTailPos?.getD pos)).line
      for m in msgs.toList do
        if line ≤ m.pos.line && m.pos.line ≤ stop && m.severity == .warning then
          let text ← m.data.toString
          let some c := cases.find? fun c => ["deprecated","elaboration"].contains c.phase &&
              keys.contains c.kind && text.startsWith c.expect
            | throw <| IO.userError s!"unexpected warning {root} {text}"
          warned := warned.push c.kind
    rows := rows.push <| Json.mkObj [("root", toJson root), ("line", toJson line),
      ("command", toJson cmd.getKind.toString), ("kinds", toJson keys), ("outputs", toJson outputs),
      ("alternatives", Json.arr alternatives), ("generated", toJson generatedHere), ("forms", toJson forms)]
  unless !roots.isEmpty && roots.toList.eraseDups.length == roots.size do throw <| IO.userError "surface roots"
  unless linked == generated.size && !generated.isEmpty do throw <| IO.userError "generated link"
  unless warned.size == (msgs.toList.filter (·.severity == .warning)).length do throw <| IO.userError "warnings"
  let all := roots ++ generated.map (·.1)
  let index := Json.mkObj [("lean", toJson versionString), ("roots", toJson (all.map Name.toString)),
    ("generated", toJson generated.size), ("warned", toJson warned), ("rows", Json.arr rows)]
  IO.FS.writeFile (dir / "index.json") (index.compress ++ "\n")
  smallExport env do
    initState env
    dumpMetadata
    for n in all do dumpConstant n

private structure CategoryInput where
  category : String
  source : String
  deriving FromJson

private structure CategoryShape extends CategoryInput where
  kinds : Array String
  parents : Array Nat
  deriving ToJson

private partial def projectCategory (spec : Parser.ParserCategory) (s : Syntax) (parent : Nat)
    (acc : CategoryShape) : CategoryShape := Id.run do
  let .node _ k args := s | return acc
  let (acc, parent) := if spec.kinds.contains k then
      ({ acc with kinds := acc.kinds.push k.toString, parents := acc.parents.push parent }, acc.kinds.size + 1)
    else (acc, parent)
  if quotation k then return acc
  return args.foldl (fun a c => projectCategory spec c parent a) acc

private def categoryShape (env : Environment) (input : CategoryInput) : IO CategoryShape := do
  let cat := Name.mkSimple input.category
  let some spec := Parser.getParserCategory? env cat | throw <| IO.userError s!"category {cat}"
  let src := input.source
  let tree ← IO.ofExcept <| Parser.runParserCategory env cat src
  unless tree.getPos? == some 0 && tree.getTailPos? == some src.rawEndPos do
    throw <| IO.userError s!"span {cat} {src}"
  if let .ok _ := Parser.runParserCategory env cat (src ++ "\n)") then
    throw <| IO.userError s!"trailing token {cat} {src}"
  let shape := projectCategory spec tree 0 ⟨input, #[], #[]⟩
  if !shape.kinds.isEmpty then return shape
  let k := if tree.isIdent && tree.getId.toString == src && cat == `level then `Lean.Parser.Level.ident
    else if tree.isNatLit?.isSome && tree.isNatLit? == src.toNat? then
      match cat with
      | `level => `Lean.Parser.Level.num
      | `prec => `Lean.Parser.Syntax.numPrec
      | `prio => `Lean.Parser.Priority.numPrio
      | _ => Name.anonymous
    else Name.anonymous
  unless spec.kinds.contains k do throw <| IO.userError s!"lexical {cat} {src}"
  return ⟨input, #[k.toString], #[0]⟩

private def categories (line : Nat) : IO Unit := do
  unsafe enableInitializersExecution
  let env ← importModules #[{module := `Init}] {} (loadExts := true)
  let mut registry := #[]
  if line == 0 then
    let cats := (Parser.parserExtension.getState env).categories.toList.toArray
    for (cat, spec) in cats.qsort (fun a b => a.1.toString < b.1.toString) do
      let kinds := spec.kinds.foldl (fun a k _ => a.push k.toString) (#[] : Array String)
      if kinds.isEmpty then
        if let .ok _ := Parser.runParserCategory env cat "x" then
          throw <| IO.userError s!"expected empty {cat}"
      registry := registry.push <| Json.mkObj [("category", toJson cat.toString),
        ("kinds", toJson (kinds.qsort (· < ·)))]
  let data ← IO.FS.readFile "tests/fixtures/categories.ndjson"
  let mut shapes := #[]
  let rows := data.trimAscii.toString.splitOn "\n"
  for row in rows, i in [:rows.length] do
    if line != 0 && i + 1 != line then continue
    let input : CategoryInput ← IO.ofExcept <| (Json.parse row).bind fromJson?
    shapes := shapes.push (← categoryShape env input)
  if shapes.isEmpty then throw <| IO.userError "category line"
  IO.println (Json.mkObj [("registry", .arr registry), ("shapes", toJson shapes)]).compress

private abbrev Span := Name × Nat × Nat

private def keyOf (s : Syntax) : Option Span := do
  let .node _ k _ := s | none
  return (k, (← s.getPos?).byteIdx, (← s.getTailPos?).byteIdx)

private partial def traceSpans (t : Elab.InfoTree) (acc : Std.HashSet Span) : Std.HashSet Span :=
  match t with
  | .context _ t => traceSpans t acc
  | .node i cs =>
    let more := match i with
      | .ofTacticInfo _ | .ofMacroExpansionInfo _ | .ofTermInfo _ | .ofCommandInfo _ =>
        if let some p := keyOf i.stx then acc.insert p else acc
      | _ => acc
    cs.foldl (fun out c => traceSpans c out) more
  | .hole _ => acc

private partial def stepKinds (keys : NameSet) (hits : Std.HashSet Span) (s : Syntax)
    (acc : NameSet × NameSet) : NameSet × NameSet := Id.run do
  let .node _ k children := s | return acc
  if quotation k then return acc
  let mut (used, traced) := acc
  if keys.contains k then
    used := used.insert k
    if let some p := keyOf s then
      if hits.contains p then traced := traced.insert k
  return children.foldl (fun out child => stepKinds keys hits child out) (used, traced)

private def stepsIndex (base : Environment) (st : Elab.Frontend.State) (ctx : Parser.InputContext) : IO (Array Name × Json) := do
  let mut reg : NameSet := {}
  for (cat, spec) in (Parser.parserExtension.getState base).categories.toList do
    if [`command, `term, `tactic].contains cat then continue
    reg := spec.kinds.foldl (fun a k _ => a.insert k) reg
  let trees := st.commandState.infoState.trees
  let spans := trees.foldl (fun a t => traceSpans t a) {}
  let env := st.commandState.env
  let mut roots := #[]
  let mut rows := #[]
  for cmd in st.commands do
    let (kinds, traced) := stepKinds reg spans cmd ({}, {})
    let ns := theoremNames cmd #[] `Steps
    if ns.size > 1 then throw <| IO.userError "compound proof"
    if kinds.isEmpty && ns.isEmpty then continue
    let some pos := cmd.getPos? | throw <| IO.userError "position"
    let line := (ctx.fileMap.toPosition pos).line
    let root ← if let some n := ns[0]? then do
        unless (env.constants.map₂.contains n && (env.find? n).any (·.isTheorem)) do
          throw <| IO.userError s!"proof {n}"
        pure n.toString
      else pure ""
    roots := roots ++ ns
    rows := rows.push <| Json.mkObj [("root", toJson root), ("line", toJson line),
      ("kinds", toJson ((kinds.toList.map Name.toString).mergeSort)),
      ("traced", toJson ((traced.toList.map Name.toString).mergeSort))]
  unless !roots.isEmpty && roots.toList.eraseDups.length == roots.size do throw <| IO.userError "step roots"
  let actual := env.constants.map₂.foldl (fun a n c =>
    if c.isTheorem && n.getPrefix == `Steps then a.insert n else a) ({} : NameSet)
  unless actual.toList.length == roots.size && roots.all actual.contains do throw <| IO.userError "step inventory"
  return (roots, Json.mkObj [("rows", .arr rows), ("roots", toJson (roots.map Name.toString))])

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
  if mod == `Blocks then
    let roots := env.constants.map₂.foldl (fun ns n c =>
      if n.getPrefix == mod && (c.isInductive || c.isTheorem) then ns.push n else ns) (#[] : Array Name)
    unless roots.size == 16 do throw <| IO.userError s!"block inventory {roots.size}"
    return ← smallExport env do
      initState env
      dumpMetadata
      for n in roots.qsort Name.quickLt do dumpConstant n
  if mod == `Steps && target.isSome then
    let (roots, index) ← stepsIndex base st ctx
    IO.FS.writeFile (target.get! / "index.json") (index.compress ++ "\n")
    return ← smallExport env do
      initState env
      dumpMetadata
      for n in roots do dumpConstant n
  if mod == `Surface then
    if let some dir := target then return ← surface dir env st.commands ctx st.commandState.messages
  let syntaxKinds := st.commands.foldl (fun ks s => visitSyntax s ks) ({} : NameSet)
  let explicitRoots := if target.isSome then st.commands.foldl (fun ns s => theoremNames s ns) #[] else #[]
  let mut roots := #[]
  for (n, c) in env.constants.map₂ do
    if c.isTheorem && (n.getPrefix == mod || explicitRoots.contains n) then roots := roots.push n
  let names := roots.qsort Name.quickLt
  if names.isEmpty then throw <| IO.userError "no roots"
  let usage := categoryUsage base syntaxKinds names
  let some dir := target | do IO.println usage.compress; return
  IO.FS.writeFile (dir / "usage.json") (usage.compress ++ "\n")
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
  if let ["--categories", line] := args then
    let some n := line.toNat? | throw <| IO.userError "line"
    return ← categories n
  if let ["--ranges", file] := args then return ← dumpRanges file
  if let ["--scan", file] := args then return ← scanSources file
  if let ["--witnesses", file] := args then return ← exportCases file
  if let ["--certificate", dir] := args then return ← certificate dir false
  if let ["--grind-certificate", dir] := args then return ← certificate dir true
  if let ["--controls", dir, query] := args then return ← controls dir query false
  if let ["--step-controls", dir, query] := args then return ← controls dir query true
  if let ["--blocks"] := args then return ← exampleSource "tests/Blocks.lean" `Blocks none
  if let ["--steps", dir] := args then return ← exampleSource "tests/Steps.lean" `Steps (some dir)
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
