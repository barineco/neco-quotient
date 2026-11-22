from .model import (
    ActiveBasis,
    BranchRoot,
    Dematerialize,
    DematerializeWitness,
    ErasureDecision,
    ErasureRequest,
    ExternalReobservation,
    ExternalReobservationReason,
    FutureUse,
    Irrecoverable,
    LiveMembership,
    LiveSet,
    MissingInput,
    ObservationNotPreserved,
    OutstandingEffect,
    OutstandingSignal,
    Recoverability,
    Rejected,
    Retain,
    RetentionReason,
)


def judge_erasure[I, B, K, W, O](
    request: ErasureRequest[I, B, O],
    live: LiveSet[I, B],
    recoverability: Recoverability[K, W] | None,
) -> ErasureDecision[I, B, K, W, O]:
    return judge_erasure_by(request, LiveMembership.of_live_set(live), recoverability)


def judge_erasure_by[I, B, K, W, O](
    request: ErasureRequest[I, B, O],
    live: LiveMembership[I, B],
    recoverability: Recoverability[K, W] | None,
) -> ErasureDecision[I, B, K, W, O]:
    if recoverability is None:
        return Rejected(MissingInput.RECOVERABILITY_UNKNOWN)
    if isinstance(recoverability, Irrecoverable) and not request.removed_observations:
        return Rejected(MissingInput.REMOVED_OBSERVATIONS_UNDECLARED)

    target = request.target
    reasons: list[RetentionReason[I, B, O]] = []
    if request.target_basis is not None:
        if live.active_basis(request.target_basis):
            reasons.append(ActiveBasis(request.target_basis))
    if live.branch_root(target):
        reasons.append(BranchRoot(target))
    if live.future_use(target):
        reasons.append(FutureUse(target))
    if live.outstanding_effect(target):
        reasons.append(OutstandingEffect(target))
    if live.outstanding_signal(target):
        reasons.append(OutstandingSignal(target))
    if isinstance(recoverability, ExternalReobservation):
        reasons.append(ExternalReobservationReason())
    if isinstance(recoverability, Irrecoverable):
        for observation in request.removed_observations:
            if observation in request.preserved_observations:
                reasons.append(ObservationNotPreserved(observation))

    if not reasons:
        return Dematerialize(
            DematerializeWitness(target, recoverability, request.removed_observations)
        )
    return Retain(reasons)
