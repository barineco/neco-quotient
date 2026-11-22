import {
  judgeErasure,
  type DematerializeWitness,
  type Equalities,
  type ErasureDecision,
  type ErasureRequest,
  type LiveSet,
  type MissingInput,
  type Recoverability,
  type RetentionReason,
} from "../src/index.ts";

type Identifier = { readonly id: number };
type Basis = symbol;
type Observation = bigint;
type Key = Uint8Array;
type Witness = readonly [string, number];

const equalities: Equalities<Identifier, Basis, Observation> = {
  sameIdentifier: (left, right) => left.id === right.id,
  sameBasis: (left, right) => left === right,
  sameObservation: (left, right) => left === right,
};

const target: Identifier = { id: 1 };
const request: ErasureRequest<Identifier, Basis, Observation> = {
  target,
  targetBasis: null,
  removedObservations: [1n],
  preservedObservations: [],
};
const live: LiveSet<Identifier, Basis> = {
  activeBases: [],
  branchRoots: [],
  futureUses: [],
  outstandingEffects: [],
  outstandingSignals: [],
};
const recoverability: Recoverability<Key, Witness> = {
  kind: "checkpoint",
  checkpoint: new Uint8Array(),
  witness: ["proof", 1],
};

const decision: ErasureDecision<Identifier, Basis, Key, Witness, Observation> = judgeErasure(
  request,
  live,
  recoverability,
  equalities,
);

export function describe(value: typeof decision): string {
  switch (value.kind) {
    case "dematerialize": {
      const witness: DematerializeWitness<Identifier, Key, Witness, Observation> = value.witness;
      return String(witness.target.id);
    }
    case "retain": {
      const reasons: readonly RetentionReason<Identifier, Basis, Observation>[] = value.reasons;
      return String(reasons.length);
    }
    case "rejected": {
      const missing: MissingInput = value.missing;
      return missing;
    }
  }
}
