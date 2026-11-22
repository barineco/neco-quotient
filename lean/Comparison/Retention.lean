import Lean.Data.Json
import NecoQuotient

set_option autoImplicit false

namespace NecoQuotient.Comparison.Retention

open Lean
open NecoQuotient

abbrev Request := ErasureRequest String String String
abbrev Live := LiveSet String String
abbrev Recov := Recoverability String String
abbrev Decision := ErasureDecision String String String String String

structure Case where
  name : String
  request : Request
  live : Live
  recoverability : Option Recov

def strField (object : Json) (key : String) : Except String String := do
  let value ← object.getObjVal? key
  value.getStr?

def strListField (object : Json) (key : String) : Except String (List String) := do
  let value ← object.getObjVal? key
  let items ← value.getArr?
  items.toList.mapM (fun item => item.getStr?)

def optStrField (object : Json) (key : String) : Except String (Option String) := do
  let value ← object.getObjVal? key
  match value with
  | .null => return none
  | .str text => return some text
  | _ => throw s!"{key} is neither null nor a string"

def requestOf (object : Json) : Except String Request := do
  return {
    target := ← strField object "target"
    targetBasis := ← optStrField object "target_basis"
    removedObservations := ← strListField object "removed_observations"
    preservedObservations := ← strListField object "preserved_observations"
  }

def liveOf (object : Json) : Except String Live := do
  return {
    activeBases := ← strListField object "active_bases"
    branchRoots := ← strListField object "branch_roots"
    futureUses := ← strListField object "future_uses"
    outstandingEffects := ← strListField object "outstanding_effects"
    outstandingSignals := ← strListField object "outstanding_signals"
  }

def recoverabilityOf (object : Json) : Except String Recov := do
  let kind ← strField object "kind"
  match kind with
  | "source" => return .source (← strField object "key")
  | "checkpoint" => return .checkpoint (← strField object "checkpoint") (← strField object "witness")
  | "replay" => return .replay (← strField object "derivation")
  | "external_reobservation" => return .externalReobservation
  | "irrecoverable" => return .irrecoverable
  | _ => throw s!"unknown recoverability {kind}"

def caseOf (object : Json) : Except String Case := do
  let name ← strField object "name"
  let request ← requestOf (← object.getObjVal? "request")
  let live ← liveOf (← object.getObjVal? "live")
  let recoverability ←
    match ← object.getObjVal? "recoverability" with
    | .null => pure none
    | value => pure (some (← recoverabilityOf value))
  return { name := name, request := request, live := live, recoverability := recoverability }

def load (text : String) : Except String (List Case) := do
  let root ← Json.parse text
  let rows ← root.getArr?
  rows.toList.mapM caseOf

def strings (values : List String) : Json :=
  Json.arr (values.toArray.map Json.str)

def recoverabilityJson : Recov → Json
  | .source key => Json.mkObj [("kind", "source"), ("key", key)]
  | .checkpoint checkpoint witness =>
    Json.mkObj [("kind", "checkpoint"), ("checkpoint", checkpoint), ("witness", witness)]
  | .replay derivation => Json.mkObj [("kind", "replay"), ("derivation", derivation)]
  | .externalReobservation => Json.mkObj [("kind", "external_reobservation")]
  | .irrecoverable => Json.mkObj [("kind", "irrecoverable")]

def reasonJson : RetentionReason String String String → Json
  | .activeBasis basis => Json.mkObj [("kind", "active_basis"), ("value", basis)]
  | .branchRoot target => Json.mkObj [("kind", "branch_root"), ("value", target)]
  | .futureUse target => Json.mkObj [("kind", "future_use"), ("value", target)]
  | .outstandingEffect target => Json.mkObj [("kind", "outstanding_effect"), ("value", target)]
  | .outstandingSignal target => Json.mkObj [("kind", "outstanding_signal"), ("value", target)]
  | .externalReobservation => Json.mkObj [("kind", "external_reobservation")]
  | .observationNotPreserved observation =>
    Json.mkObj [("kind", "observation_not_preserved"), ("value", observation)]

def missingName : MissingInput → String
  | .removedObservationsUndeclared => "removed_observations_undeclared"
  | .recoverabilityUnknown => "recoverability_unknown"

def decisionJson : Decision → Json
  | .dematerialize witness =>
    Json.mkObj [("kind", "dematerialize"),
      ("witness", Json.mkObj [("target", witness.target),
        ("recoverability", recoverabilityJson witness.recoverability),
        ("removed_observations", strings witness.removedObservations)])]
  | .retain reasons =>
    Json.mkObj [("kind", "retain"), ("reasons", Json.arr (reasons.toArray.map reasonJson))]
  | .rejected missing =>
    Json.mkObj [("kind", "rejected"), ("missing", missingName missing)]

def outcomeOf (item : Case) : Json :=
  Json.mkObj [("name", item.name),
    ("decision", decisionJson (judgeErasure item.request item.live item.recoverability))]

def outcomeByOf (item : Case) : Json :=
  Json.mkObj [("name", item.name),
    ("decision", decisionJson (judgeErasureBy item.request (LiveMembership.ofLiveSet item.live) item.recoverability))]

def membershipMismatches (items : List Case) : List String :=
  (items.filter (fun item => outcomeByOf item != outcomeOf item)).map (fun item => item.name)

end NecoQuotient.Comparison.Retention
