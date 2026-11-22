export type Equality<T> = (left: T, right: T) => boolean;

export type Equalities<I, B, O> = {
  readonly sameIdentifier: Equality<I>;
  readonly sameBasis: Equality<B>;
  readonly sameObservation: Equality<O>;
};

export type LiveSet<I, B> = {
  readonly activeBases: readonly B[];
  readonly branchRoots: readonly I[];
  readonly futureUses: readonly I[];
  readonly outstandingEffects: readonly I[];
  readonly outstandingSignals: readonly I[];
};

export type LiveMembership<I, B> = {
  readonly activeBasis: (basis: B) => boolean;
  readonly branchRoot: (target: I) => boolean;
  readonly futureUse: (target: I) => boolean;
  readonly outstandingEffect: (target: I) => boolean;
  readonly outstandingSignal: (target: I) => boolean;
};

export type Recoverability<K, W> =
  | { readonly kind: "source"; readonly key: K }
  | { readonly kind: "checkpoint"; readonly checkpoint: K; readonly witness: W }
  | { readonly kind: "replay"; readonly derivation: W }
  | { readonly kind: "externalReobservation" }
  | { readonly kind: "irrecoverable" };

export type ErasureRequest<I, B, O> = {
  readonly target: I;
  readonly targetBasis: B | null;
  readonly removedObservations: readonly O[];
  readonly preservedObservations: readonly O[];
};

export type RetentionReason<I, B, O> =
  | { readonly kind: "activeBasis"; readonly basis: B }
  | { readonly kind: "branchRoot"; readonly target: I }
  | { readonly kind: "futureUse"; readonly target: I }
  | { readonly kind: "outstandingEffect"; readonly target: I }
  | { readonly kind: "outstandingSignal"; readonly target: I }
  | { readonly kind: "externalReobservation" }
  | { readonly kind: "observationNotPreserved"; readonly observation: O };

export type MissingInput = "removedObservationsUndeclared" | "recoverabilityUnknown";

export type DematerializeWitness<I, K, W, O> = {
  readonly target: I;
  readonly recoverability: Recoverability<K, W>;
  readonly removedObservations: readonly O[];
};

export type ErasureDecision<I, B, K, W, O> =
  | { readonly kind: "dematerialize"; readonly witness: DematerializeWitness<I, K, W, O> }
  | { readonly kind: "retain"; readonly reasons: readonly RetentionReason<I, B, O>[] }
  | { readonly kind: "rejected"; readonly missing: MissingInput };
