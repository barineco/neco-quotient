import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { judgeErasure, type Equalities, type LiveSet } from "../src/index.ts";

const equalities: Equalities<string, string, string> = {
  sameIdentifier: (left, right) => left === right,
  sameBasis: (left, right) => left === right,
  sameObservation: (left, right) => left === right,
};

const emptyLive: LiveSet<string, string> = {
  activeBases: [],
  branchRoots: [],
  futureUses: [],
  outstandingEffects: [],
  outstandingSignals: [],
};

function request(removed: readonly string[], preserved: readonly string[], basis: string | null = null) {
  return {
    target: "t",
    targetBasis: basis,
    removedObservations: removed,
    preservedObservations: preserved,
  };
}

describe("judgeErasure", () => {
  it("rejects a missing recoverability before any live reason", () => {
    const live = { activeBases: ["b"], branchRoots: ["t"], futureUses: ["t"], outstandingEffects: ["t"], outstandingSignals: ["t"] };
    const decision = judgeErasure<string, string, string, string, string>(request([], [], "b"), live, null, equalities);
    assert.deepEqual(decision, { kind: "rejected", missing: "recoverabilityUnknown" });
  });

  it("rejects an undeclared irrecoverable removal", () => {
    const decision = judgeErasure<string, string, string, string, string>(
      request([], ["a"]),
      emptyLive,
      { kind: "irrecoverable" },
      equalities,
    );
    assert.deepEqual(decision, { kind: "rejected", missing: "removedObservationsUndeclared" });
  });

  it("lists the five live reasons and the external reobservation in condition order", () => {
    const live = { activeBases: ["x", "b"], branchRoots: ["t"], futureUses: ["t"], outstandingEffects: ["t"], outstandingSignals: ["t"] };
    const decision = judgeErasure<string, string, string, string, string>(
      request([], [], "b"),
      live,
      { kind: "externalReobservation" },
      equalities,
    );
    assert.deepEqual(decision, {
      kind: "retain",
      reasons: [
        { kind: "activeBasis", basis: "b" },
        { kind: "branchRoot", target: "t" },
        { kind: "futureUse", target: "t" },
        { kind: "outstandingEffect", target: "t" },
        { kind: "outstandingSignal", target: "t" },
        { kind: "externalReobservation" },
      ],
    });
  });

  it("keeps preserved removed observations in removal order for an irrecoverable removal", () => {
    const decision = judgeErasure<string, string, string, string, string>(
      request(["a", "c", "a"], ["a"]),
      emptyLive,
      { kind: "irrecoverable" },
      equalities,
    );
    assert.deepEqual(decision, {
      kind: "retain",
      reasons: [
        { kind: "observationNotPreserved", observation: "a" },
        { kind: "observationNotPreserved", observation: "a" },
      ],
    });
  });

  it("dematerializes a source removal with a preserved observation", () => {
    const decision = judgeErasure<string, string, string, string, string>(
      request(["a"], ["a"]),
      emptyLive,
      { kind: "source", key: "ref" },
      equalities,
    );
    assert.deepEqual(decision, {
      kind: "dematerialize",
      witness: { target: "t", recoverability: { kind: "source", key: "ref" }, removedObservations: ["a"] },
    });
  });
});
