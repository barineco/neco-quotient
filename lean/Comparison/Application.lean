import Lean.Data.Json
import NecoQuotient

set_option autoImplicit false

namespace NecoQuotient.Comparison.Application

open Lean
open NecoQuotient

structure Case where
  name : String
  entries : List (String × String)
  lookup : String

def entryOf (object : Json) : Except String (String × String) := do
  let key ← (← object.getObjVal? "key").getStr?
  let value ← (← object.getObjVal? "value").getStr?
  return (key, value)

def caseOf (object : Json) : Except String Case := do
  let name ← (← object.getObjVal? "name").getStr?
  let rows ← (← object.getObjVal? "entries").getArr?
  let entries ← rows.toList.mapM entryOf
  let lookup ← (← object.getObjVal? "lookup").getStr?
  return { name := name, entries := entries, lookup := lookup }

def load (text : String) : Except String (List Case) := do
  let root ← Json.parse text
  let rows ← root.getArr?
  rows.toList.mapM caseOf

def entryJson (entry : String × String) : Json :=
  Json.mkObj [("key", entry.1), ("value", entry.2)]

def appliedJson : Applied String String → Json
  | .value w => Json.mkObj [("kind", "value"), ("value", w)]
  | .residual k => Json.mkObj [("kind", "residual"), ("key", k)]

def outcomeOf (item : Case) : Json :=
  match keyedBlocksOf item.entries with
  | .error k =>
    Json.mkObj [("name", item.name),
      ("construction", Json.mkObj [("kind", "duplicate"), ("key", k)]),
      ("application", Json.null)]
  | .ok Q =>
    Json.mkObj [("name", item.name),
      ("construction", Json.mkObj [("kind", "ok"),
        ("entries", Json.arr (Q.entries.toArray.map entryJson))]),
      ("application", appliedJson (Q.apply item.lookup))]

end NecoQuotient.Comparison.Application
