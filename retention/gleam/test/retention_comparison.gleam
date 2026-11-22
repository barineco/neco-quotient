import gleam/bit_array
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{type Option}
import gleam/set
import neco_quotient_retention.{
  type ErasureDecision, type ErasureRequest, type LiveMembership, type LiveSet,
  type Recoverability, type RetentionReason, ActiveBasis, BranchRoot, Checkpoint,
  Dematerialize, DematerializeWitness, ErasureRequest, ExternalReobservation,
  ExternalReobservationReason, FutureUse, Irrecoverable, LiveMembership, LiveSet,
  ObservationNotPreserved, OutstandingEffect, OutstandingSignal,
  RecoverabilityUnknown, Rejected, RemovedObservationsUndeclared, Replay, Retain,
  Source, judge_erasure, judge_erasure_by,
}

type Decision =
  ErasureDecision(String, String, String, String, String)

type Row {
  Row(
    name: String,
    request: ErasureRequest(String, String, String),
    live: LiveSet(String, String),
    recoverability: Option(Recoverability(String, String)),
  )
}

type Outcome {
  Outcome(name: String, decision: Decision)
}

@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, Dynamic)

@external(erlang, "json", "decode")
fn json_decode(bytes: BitArray) -> Dynamic

pub fn run() -> Nil {
  outcomes_match_lean_outcomes()
  outcomes_by_match_lean_outcomes()
}

fn read_bytes(name: String) -> BitArray {
  let assert Ok(bytes) =
    read_file("../../comparison/retention-judgment/" <> name)
  let assert Ok(_) = bit_array.to_string(bytes)
  bytes
}

fn strings() -> decode.Decoder(List(String)) {
  decode.list(decode.string)
}

fn recoverability_decoder() -> decode.Decoder(Recoverability(String, String)) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "source" -> {
      use key <- decode.field("key", decode.string)
      decode.success(Source(key))
    }
    "checkpoint" -> {
      use checkpoint <- decode.field("checkpoint", decode.string)
      use witness <- decode.field("witness", decode.string)
      decode.success(Checkpoint(checkpoint, witness))
    }
    "replay" -> {
      use derivation <- decode.field("derivation", decode.string)
      decode.success(Replay(derivation))
    }
    "external_reobservation" -> decode.success(ExternalReobservation)
    _ -> decode.success(Irrecoverable)
  }
}

fn request_decoder() -> decode.Decoder(ErasureRequest(String, String, String)) {
  use target <- decode.field("target", decode.string)
  use target_basis <- decode.field(
    "target_basis",
    decode.optional(decode.string),
  )
  use removed <- decode.field("removed_observations", strings())
  use preserved <- decode.field("preserved_observations", strings())
  decode.success(ErasureRequest(target, target_basis, removed, preserved))
}

fn live_decoder() -> decode.Decoder(LiveSet(String, String)) {
  use active_bases <- decode.field("active_bases", strings())
  use branch_roots <- decode.field("branch_roots", strings())
  use future_uses <- decode.field("future_uses", strings())
  use outstanding_effects <- decode.field("outstanding_effects", strings())
  use outstanding_signals <- decode.field("outstanding_signals", strings())
  decode.success(LiveSet(
    active_bases,
    branch_roots,
    future_uses,
    outstanding_effects,
    outstanding_signals,
  ))
}

fn row_decoder() -> decode.Decoder(Row) {
  use name <- decode.field("name", decode.string)
  use request <- decode.field("request", request_decoder())
  use live <- decode.field("live", live_decoder())
  use recoverability <- decode.field(
    "recoverability",
    decode.optional(recoverability_decoder()),
  )
  decode.success(Row(name, request, live, recoverability))
}

fn reason_decoder() -> decode.Decoder(RetentionReason(String, String, String)) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "external_reobservation" -> decode.success(ExternalReobservationReason)
    _ -> {
      use value <- decode.field("value", decode.string)
      case kind {
        "active_basis" -> decode.success(ActiveBasis(value))
        "branch_root" -> decode.success(BranchRoot(value))
        "future_use" -> decode.success(FutureUse(value))
        "outstanding_effect" -> decode.success(OutstandingEffect(value))
        "outstanding_signal" -> decode.success(OutstandingSignal(value))
        _ -> decode.success(ObservationNotPreserved(value))
      }
    }
  }
}

fn witness_decoder() {
  use target <- decode.field("target", decode.string)
  use recoverability <- decode.field("recoverability", recoverability_decoder())
  use removed <- decode.field("removed_observations", strings())
  decode.success(DematerializeWitness(target, recoverability, removed))
}

fn decision_decoder() -> decode.Decoder(Decision) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "dematerialize" -> {
      use witness <- decode.field("witness", witness_decoder())
      decode.success(Dematerialize(witness))
    }
    "retain" -> {
      use reasons <- decode.field("reasons", decode.list(reason_decoder()))
      decode.success(Retain(reasons))
    }
    _ -> {
      use missing <- decode.field("missing", decode.string)
      case missing {
        "recoverability_unknown" ->
          decode.success(Rejected(RecoverabilityUnknown))
        _ -> decode.success(Rejected(RemovedObservationsUndeclared))
      }
    }
  }
}

fn outcome_decoder() -> decode.Decoder(Outcome) {
  use name <- decode.field("name", decode.string)
  use decision <- decode.field("decision", decision_decoder())
  decode.success(Outcome(name, decision))
}

fn rows() -> List(Row) {
  let assert Ok(rows) =
    decode.run(
      json_decode(read_bytes("cases.json")),
      decode.list(row_decoder()),
    )
  rows
}

fn outcomes() -> List(Outcome) {
  let assert Ok(outcomes) =
    decode.run(
      json_decode(read_bytes("lean-outcomes.json")),
      decode.list(outcome_decoder()),
    )
  outcomes
}

pub fn outcomes_match_lean_outcomes() -> Nil {
  let cases = rows()
  let lean = outcomes()
  let assert True = list.length(cases) == list.length(lean)
  let differences =
    list.zip(cases, lean)
    |> list.filter(fn(pair) {
      let #(row, expected) = pair
      let decision = judge_erasure(row.request, row.live, row.recoverability)
      row.name != expected.name || decision != expected.decision
    })
  io.println_error(
    "retention-judgment compared="
    <> int.to_string(list.length(cases))
    <> " diff="
    <> int.to_string(list.length(differences)),
  )
  let assert [] = differences
  Nil
}

fn membership_of(
  live: LiveSet(String, String),
) -> LiveMembership(String, String) {
  let active_bases = set.from_list(live.active_bases)
  let branch_roots = set.from_list(live.branch_roots)
  let future_uses = set.from_list(live.future_uses)
  let outstanding_effects = set.from_list(live.outstanding_effects)
  let outstanding_signals = set.from_list(live.outstanding_signals)
  LiveMembership(
    active_basis: fn(basis) { set.contains(active_bases, basis) },
    branch_root: fn(target) { set.contains(branch_roots, target) },
    future_use: fn(target) { set.contains(future_uses, target) },
    outstanding_effect: fn(target) { set.contains(outstanding_effects, target) },
    outstanding_signal: fn(target) { set.contains(outstanding_signals, target) },
  )
}

pub fn outcomes_by_match_lean_outcomes() -> Nil {
  let cases = rows()
  let lean = outcomes()
  let assert True = list.length(cases) == list.length(lean)
  let differences =
    list.zip(cases, lean)
    |> list.filter(fn(pair) {
      let #(row, expected) = pair
      let decision =
        judge_erasure_by(
          row.request,
          membership_of(row.live),
          row.recoverability,
        )
      row.name != expected.name || decision != expected.decision
    })
  io.println_error(
    "retention-judgment-by compared="
    <> int.to_string(list.length(cases))
    <> " diff="
    <> int.to_string(list.length(differences)),
  )
  let assert [] = differences
  Nil
}
