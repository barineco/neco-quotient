import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { describe, it } from "node:test";
import {
  judgeErasure,
  judgeErasureBy,
  type Equalities,
  type ErasureDecision,
  type Recoverability,
  type RetentionReason,
} from "../src/index.ts";

const CASES_URL = new URL("../../../comparison/retention-judgment/cases.json", import.meta.url);
const OUTCOMES_URL = new URL(
  "../../../comparison/retention-judgment/lean-outcomes.json",
  import.meta.url,
);

type WireRecoverability =
  | { readonly kind: "source"; readonly key: string }
  | { readonly kind: "checkpoint"; readonly checkpoint: string; readonly witness: string }
  | { readonly kind: "replay"; readonly derivation: string }
  | { readonly kind: "external_reobservation" }
  | { readonly kind: "irrecoverable" };

type CaseRow = {
  readonly name: string;
  readonly request: {
    readonly target: string;
    readonly target_basis: string | null;
    readonly removed_observations: readonly string[];
    readonly preserved_observations: readonly string[];
  };
  readonly live: {
    readonly active_bases: readonly string[];
    readonly branch_roots: readonly string[];
    readonly future_uses: readonly string[];
    readonly outstanding_effects: readonly string[];
    readonly outstanding_signals: readonly string[];
  };
  readonly recoverability: WireRecoverability | null;
};

type Json = null | boolean | string | readonly Json[] | { readonly [key: string]: Json };
type OutcomeRow = { readonly name: string; readonly decision: Json };

const equalities: Equalities<string, string, string> = {
  sameIdentifier: (left, right) => left === right,
  sameBasis: (left, right) => left === right,
  sameObservation: (left, right) => left === right,
};

function recoverabilityOf(wire: WireRecoverability | null): Recoverability<string, string> | null {
  if (wire === null) return null;
  switch (wire.kind) {
    case "source":
      return { kind: "source", key: wire.key };
    case "checkpoint":
      return { kind: "checkpoint", checkpoint: wire.checkpoint, witness: wire.witness };
    case "replay":
      return { kind: "replay", derivation: wire.derivation };
    case "external_reobservation":
      return { kind: "externalReobservation" };
    case "irrecoverable":
      return { kind: "irrecoverable" };
  }
}

function recoverabilityJson(value: Recoverability<string, string>): Json {
  switch (value.kind) {
    case "source":
      return { kind: "source", key: value.key };
    case "checkpoint":
      return { kind: "checkpoint", checkpoint: value.checkpoint, witness: value.witness };
    case "replay":
      return { kind: "replay", derivation: value.derivation };
    case "externalReobservation":
      return { kind: "external_reobservation" };
    case "irrecoverable":
      return { kind: "irrecoverable" };
  }
}

function reasonJson(reason: RetentionReason<string, string, string>): Json {
  switch (reason.kind) {
    case "activeBasis":
      return { kind: "active_basis", value: reason.basis };
    case "branchRoot":
      return { kind: "branch_root", value: reason.target };
    case "futureUse":
      return { kind: "future_use", value: reason.target };
    case "outstandingEffect":
      return { kind: "outstanding_effect", value: reason.target };
    case "outstandingSignal":
      return { kind: "outstanding_signal", value: reason.target };
    case "externalReobservation":
      return { kind: "external_reobservation" };
    case "observationNotPreserved":
      return { kind: "observation_not_preserved", value: reason.observation };
  }
}

function decisionJson(decision: ErasureDecision<string, string, string, string, string>): Json {
  switch (decision.kind) {
    case "dematerialize":
      return {
        kind: "dematerialize",
        witness: {
          target: decision.witness.target,
          recoverability: recoverabilityJson(decision.witness.recoverability),
          removed_observations: [...decision.witness.removedObservations],
        },
      };
    case "retain":
      return { kind: "retain", reasons: decision.reasons.map(reasonJson) };
    case "rejected":
      return {
        kind: "rejected",
        missing:
          decision.missing === "recoverabilityUnknown"
            ? "recoverability_unknown"
            : "removed_observations_undeclared",
      };
  }
}

function outcomeOf(row: CaseRow): OutcomeRow {
  const decision = judgeErasure(
    {
      target: row.request.target,
      targetBasis: row.request.target_basis,
      removedObservations: row.request.removed_observations,
      preservedObservations: row.request.preserved_observations,
    },
    {
      activeBases: row.live.active_bases,
      branchRoots: row.live.branch_roots,
      futureUses: row.live.future_uses,
      outstandingEffects: row.live.outstanding_effects,
      outstandingSignals: row.live.outstanding_signals,
    },
    recoverabilityOf(row.recoverability),
    equalities,
  );
  return { name: row.name, decision: decisionJson(decision) };
}

function outcomeByOf(row: CaseRow): OutcomeRow {
  const activeBases = new Set(row.live.active_bases);
  const branchRoots = new Set(row.live.branch_roots);
  const futureUses = new Set(row.live.future_uses);
  const outstandingEffects = new Set(row.live.outstanding_effects);
  const outstandingSignals = new Set(row.live.outstanding_signals);
  const decision = judgeErasureBy(
    {
      target: row.request.target,
      targetBasis: row.request.target_basis,
      removedObservations: row.request.removed_observations,
      preservedObservations: row.request.preserved_observations,
    },
    {
      activeBasis: (basis) => activeBases.has(basis),
      branchRoot: (target) => branchRoots.has(target),
      futureUse: (target) => futureUses.has(target),
      outstandingEffect: (target) => outstandingEffects.has(target),
      outstandingSignal: (target) => outstandingSignals.has(target),
    },
    recoverabilityOf(row.recoverability),
    equalities,
  );
  return { name: row.name, decision: decisionJson(decision) };
}

function compactJson(value: Json): string {
  if (value === null || typeof value === "boolean") return String(value);
  if (typeof value === "string") return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map((item) => compactJson(item as Json)).join(",")}]`;
  const object = value as { readonly [key: string]: Json };
  const keys = Object.keys(object).sort((left, right) =>
    Buffer.compare(Buffer.from(left, "utf8"), Buffer.from(right, "utf8")),
  );
  return `{${keys.map((key) => `${JSON.stringify(key)}:${compactJson(object[key] as Json)}`).join(",")}}`;
}

const casesText = readFileSync(CASES_URL, "utf8");
const outcomesText = readFileSync(OUTCOMES_URL, "utf8");
const cases = JSON.parse(casesText) as CaseRow[];
const lean = JSON.parse(outcomesText) as OutcomeRow[];

describe("retention judgment comparison", () => {
  it("reads the input files in canonical form", () => {
    assert.equal(compactJson(cases as unknown as Json), casesText);
    assert.equal(compactJson(lean as unknown as Json), outcomesText);
  });

  it("matches the Lean outcomes", () => {
    assert.equal(cases.length, lean.length);
    const differences = cases.filter((row, index) => {
      const expected = lean[index] as OutcomeRow;
      return compactJson(outcomeOf(row) as unknown as Json) !== compactJson(expected as unknown as Json);
    });
    console.error(`retention-judgment compared=${cases.length} diff=${differences.length}`);
    assert.deepEqual(
      differences.map((row) => row.name),
      [],
    );
  });

  it("matches the Lean outcomes through membership functions", () => {
    assert.equal(cases.length, lean.length);
    const differences = cases.filter((row, index) => {
      const expected = lean[index] as OutcomeRow;
      return compactJson(outcomeByOf(row) as unknown as Json) !== compactJson(expected as unknown as Json);
    });
    console.error(`retention-judgment-by compared=${cases.length} diff=${differences.length}`);
    assert.deepEqual(
      differences.map((row) => row.name),
      [],
    );
  });

  it("has unique names and every decision kind", () => {
    const names = cases.map((row) => row.name);
    assert.equal(new Set(names).size, names.length);
    assert.deepEqual(names, lean.map((row) => row.name));
    const kinds = new Set(lean.map((row) => (row.decision as { kind: string }).kind));
    assert.deepEqual(kinds, new Set(["dematerialize", "retain", "rejected"]));
  });
});
