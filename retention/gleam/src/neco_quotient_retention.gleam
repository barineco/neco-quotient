import gleam/list
import gleam/option.{type Option, None, Some}

pub type LiveSet(i, b) {
  LiveSet(
    active_bases: List(b),
    branch_roots: List(i),
    future_uses: List(i),
    outstanding_effects: List(i),
    outstanding_signals: List(i),
  )
}

pub type LiveMembership(i, b) {
  LiveMembership(
    active_basis: fn(b) -> Bool,
    branch_root: fn(i) -> Bool,
    future_use: fn(i) -> Bool,
    outstanding_effect: fn(i) -> Bool,
    outstanding_signal: fn(i) -> Bool,
  )
}

pub fn live_membership_of_live_set(
  live: LiveSet(i, b),
) -> LiveMembership(i, b) {
  LiveMembership(
    active_basis: fn(basis) { list.contains(live.active_bases, basis) },
    branch_root: fn(target) { list.contains(live.branch_roots, target) },
    future_use: fn(target) { list.contains(live.future_uses, target) },
    outstanding_effect: fn(target) {
      list.contains(live.outstanding_effects, target)
    },
    outstanding_signal: fn(target) {
      list.contains(live.outstanding_signals, target)
    },
  )
}

pub type Recoverability(k, w) {
  Source(key: k)
  Checkpoint(checkpoint: k, witness: w)
  Replay(derivation: w)
  ExternalReobservation
  Irrecoverable
}

pub type ErasureRequest(i, b, o) {
  ErasureRequest(
    target: i,
    target_basis: Option(b),
    removed_observations: List(o),
    preserved_observations: List(o),
  )
}

pub type RetentionReason(i, b, o) {
  ActiveBasis(basis: b)
  BranchRoot(target: i)
  FutureUse(target: i)
  OutstandingEffect(target: i)
  OutstandingSignal(target: i)
  ExternalReobservationReason
  ObservationNotPreserved(observation: o)
}

pub type MissingInput {
  RemovedObservationsUndeclared
  RecoverabilityUnknown
}

pub type DematerializeWitness(i, k, w, o) {
  DematerializeWitness(
    target: i,
    recoverability: Recoverability(k, w),
    removed_observations: List(o),
  )
}

pub type ErasureDecision(i, b, k, w, o) {
  Dematerialize(witness: DematerializeWitness(i, k, w, o))
  Retain(reasons: List(RetentionReason(i, b, o)))
  Rejected(missing: MissingInput)
}

pub fn judge_erasure(
  request: ErasureRequest(i, b, o),
  live: LiveSet(i, b),
  recoverability: Option(Recoverability(k, w)),
) -> ErasureDecision(i, b, k, w, o) {
  judge_erasure_by(request, live_membership_of_live_set(live), recoverability)
}

pub fn judge_erasure_by(
  request: ErasureRequest(i, b, o),
  live: LiveMembership(i, b),
  recoverability: Option(Recoverability(k, w)),
) -> ErasureDecision(i, b, k, w, o) {
  case recoverability {
    None -> Rejected(RecoverabilityUnknown)
    Some(Irrecoverable) if request.removed_observations == [] ->
      Rejected(RemovedObservationsUndeclared)
    Some(recoverability) -> decide(request, live, recoverability)
  }
}

fn decide(
  request: ErasureRequest(i, b, o),
  live: LiveMembership(i, b),
  recoverability: Recoverability(k, w),
) -> ErasureDecision(i, b, k, w, o) {
  let target = request.target
  let basis_reasons = case request.target_basis {
    Some(basis) ->
      case live.active_basis(basis) {
        True -> [ActiveBasis(basis)]
        False -> []
      }
    None -> []
  }
  let root_reasons = case live.branch_root(target) {
    True -> [BranchRoot(target)]
    False -> []
  }
  let future_reasons = case live.future_use(target) {
    True -> [FutureUse(target)]
    False -> []
  }
  let effect_reasons = case live.outstanding_effect(target) {
    True -> [OutstandingEffect(target)]
    False -> []
  }
  let signal_reasons = case live.outstanding_signal(target) {
    True -> [OutstandingSignal(target)]
    False -> []
  }
  let recovery_reasons = case recoverability {
    ExternalReobservation -> [ExternalReobservationReason]
    Irrecoverable ->
      request.removed_observations
      |> list.filter(fn(observation) {
        list.contains(request.preserved_observations, observation)
      })
      |> list.map(ObservationNotPreserved)
    _ -> []
  }
  let reasons =
    list.flatten([
      basis_reasons,
      root_reasons,
      future_reasons,
      effect_reasons,
      signal_reasons,
      recovery_reasons,
    ])
  case reasons {
    [] ->
      Dematerialize(DematerializeWitness(
        target,
        recoverability,
        request.removed_observations,
      ))
    _ -> Retain(reasons)
  }
}
