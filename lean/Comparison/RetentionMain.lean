import Lean.Data.Json
import Comparison.Retention

def main (args : List String) : IO UInt32 := do
  match args with
  | [casesPath, outcomesPath] =>
    let text ← IO.FS.readFile casesPath
    match NecoQuotient.Comparison.Retention.load text with
    | .error message =>
      IO.eprintln s!"cases: {message}"
      return 1
    | .ok items =>
      let mismatches := NecoQuotient.Comparison.Retention.membershipMismatches items
      if !mismatches.isEmpty then
        IO.eprintln s!"judgeErasureBy differs from judgeErasure: {mismatches.length} cases, first {mismatches.head?}"
        return 1
      let outcomes := items.map NecoQuotient.Comparison.Retention.outcomeOf
      IO.FS.writeFile outcomesPath (Lean.Json.arr outcomes.toArray).compress
      return 0
  | _ =>
    IO.eprintln "usage: retention_compare <cases.json> <lean-outcomes.json>"
    return 2
