import Lean.Data.Json
import Comparison.Application

def main (args : List String) : IO UInt32 := do
  match args with
  | [casesPath, outcomesPath] =>
    let text ← IO.FS.readFile casesPath
    match NecoQuotient.Comparison.Application.load text with
    | .error message =>
      IO.eprintln s!"cases: {message}"
      return 1
    | .ok items =>
      let outcomes := items.map NecoQuotient.Comparison.Application.outcomeOf
      IO.FS.writeFile outcomesPath (Lean.Json.arr outcomes.toArray).compress
      return 0
  | _ =>
    IO.eprintln "usage: application_compare <cases.json> <lean-outcomes.json>"
    return 2
