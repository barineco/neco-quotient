import gleam/option.{None, Some}
import neco_quotient_retention.{
  ActiveBasis, BranchRoot, Dematerialize, DematerializeWitness, ErasureRequest,
  ExternalReobservation, ExternalReobservationReason, FutureUse, Irrecoverable,
  LiveSet, ObservationNotPreserved, OutstandingEffect, OutstandingSignal,
  RecoverabilityUnknown, Rejected, RemovedObservationsUndeclared, Retain, Source,
  judge_erasure,
}

pub fn run() {
  missing_recoverability_is_rejected_before_any_live_reason()
  undeclared_irrecoverable_is_rejected()
  live_reasons_then_external_reobservation_follow_condition_order()
  observation_reasons_follow_removal_order()
  source_with_preserved_removed_observation_is_dematerialized()
}

fn empty_live() {
  LiveSet([], [], [], [], [])
}

fn missing_recoverability_is_rejected_before_any_live_reason() {
  let live = LiveSet(["b"], ["t"], ["t"], ["t"], ["t"])
  let request = ErasureRequest("t", Some("b"), [], [])
  let assert True =
    judge_erasure(request, live, None) == Rejected(RecoverabilityUnknown)
}

fn undeclared_irrecoverable_is_rejected() {
  let request = ErasureRequest("t", None, [], ["a"])
  let assert True =
    judge_erasure(request, empty_live(), Some(Irrecoverable))
    == Rejected(RemovedObservationsUndeclared)
}

fn live_reasons_then_external_reobservation_follow_condition_order() {
  let live = LiveSet(["x", "b"], ["t"], ["t"], ["t"], ["t"])
  let request = ErasureRequest("t", Some("b"), [], [])
  let assert True =
    judge_erasure(request, live, Some(ExternalReobservation))
    == Retain([
      ActiveBasis("b"),
      BranchRoot("t"),
      FutureUse("t"),
      OutstandingEffect("t"),
      OutstandingSignal("t"),
      ExternalReobservationReason,
    ])
}

fn observation_reasons_follow_removal_order() {
  let request = ErasureRequest("t", None, ["a", "c", "a"], ["a"])
  let assert True =
    judge_erasure(request, empty_live(), Some(Irrecoverable))
    == Retain([ObservationNotPreserved("a"), ObservationNotPreserved("a")])
}

fn source_with_preserved_removed_observation_is_dematerialized() {
  let request = ErasureRequest("t", None, ["a"], ["a"])
  let assert True =
    judge_erasure(request, empty_live(), Some(Source("ref")))
    == Dematerialize(DematerializeWitness("t", Source("ref"), ["a"]))
}
