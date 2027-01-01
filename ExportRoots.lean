import Export
open Lean

def main (args : List String) : IO Unit := do
  let module :: roots := args | throw <| IO.userError "missing module"
  if roots.isEmpty then throw <| IO.userError "missing theorem"
  initSearchPath (← findSysroot)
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
