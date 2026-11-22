import type {
  Equalities,
  ErasureDecision,
  ErasureRequest,
  LiveMembership,
  LiveSet,
  Recoverability,
  RetentionReason,
} from "./model.ts";

function includes<T>(values: readonly T[], value: T, same: (left: T, right: T) => boolean): boolean {
  return values.some((candidate) => same(candidate, value));
}

export function judgeErasure<I, B, K, W, O>(
  request: ErasureRequest<I, B, O>,
  live: LiveSet<I, B>,
  recoverability: Recoverability<K, W> | null,
  equalities: Equalities<I, B, O>,
): ErasureDecision<I, B, K, W, O> {
  return judgeErasureBy(
    request,
    {
      activeBasis: (basis) => includes(live.activeBases, basis, equalities.sameBasis),
      branchRoot: (target) => includes(live.branchRoots, target, equalities.sameIdentifier),
      futureUse: (target) => includes(live.futureUses, target, equalities.sameIdentifier),
      outstandingEffect: (target) =>
        includes(live.outstandingEffects, target, equalities.sameIdentifier),
      outstandingSignal: (target) =>
        includes(live.outstandingSignals, target, equalities.sameIdentifier),
    },
    recoverability,
    equalities,
  );
}

export function judgeErasureBy<I, B, K, W, O>(
  request: ErasureRequest<I, B, O>,
  live: LiveMembership<I, B>,
  recoverability: Recoverability<K, W> | null,
  equalities: Pick<Equalities<I, B, O>, "sameObservation">,
): ErasureDecision<I, B, K, W, O> {
  if (recoverability === null) {
    return Object.freeze({ kind: "rejected", missing: "recoverabilityUnknown" });
  }
  if (recoverability.kind === "irrecoverable" && request.removedObservations.length === 0) {
    return Object.freeze({ kind: "rejected", missing: "removedObservationsUndeclared" });
  }

  const { target, targetBasis, removedObservations, preservedObservations } = request;
  const reasons: RetentionReason<I, B, O>[] = [];
  if (targetBasis !== null) {
    if (live.activeBasis(targetBasis)) {
      reasons.push({ kind: "activeBasis", basis: targetBasis });
    }
  }
  if (live.branchRoot(target)) {
    reasons.push({ kind: "branchRoot", target });
  }
  if (live.futureUse(target)) {
    reasons.push({ kind: "futureUse", target });
  }
  if (live.outstandingEffect(target)) {
    reasons.push({ kind: "outstandingEffect", target });
  }
  if (live.outstandingSignal(target)) {
    reasons.push({ kind: "outstandingSignal", target });
  }
  if (recoverability.kind === "externalReobservation") {
    reasons.push({ kind: "externalReobservation" });
  }
  if (recoverability.kind === "irrecoverable") {
    for (const observation of removedObservations) {
      if (includes(preservedObservations, observation, equalities.sameObservation)) {
        reasons.push({ kind: "observationNotPreserved", observation });
      }
    }
  }

  if (reasons.length === 0) {
    return Object.freeze({
      kind: "dematerialize",
      witness: Object.freeze({ target, recoverability, removedObservations }),
    });
  }
  return Object.freeze({ kind: "retain", reasons: Object.freeze(reasons) });
}
