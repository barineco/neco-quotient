import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { describe, it } from "node:test";
import { isDeepStrictEqual } from "node:util";
import {
  CertificateWire,
  canonicalBytes,
  conditionName,
  decodeCanonical,
  normalizeResiduals,
  sha256Hex,
  type DigestScope,
  type EncodingCondition,
  type EncodingFailure,
  type JsonValue,
  type ProjectionDigestWire,
  type Result,
} from "../src/index.ts";

const CASES_URL = new URL("../../../comparison/canonical-encoding/cases.json", import.meta.url);
const OUTCOMES_URL = new URL(
  "../../../comparison/canonical-encoding/rust-outcomes.json",
  import.meta.url,
);

type Tree = { readonly t: string; readonly v?: unknown };
type CaseRow = { readonly name: string; readonly op: string; readonly input: unknown };
type Json = null | boolean | string | readonly Json[] | { readonly [key: string]: Json };
type OutcomeRow = { readonly name: string; readonly ok?: Json; readonly failure?: Json };

function hexOf(bytes: Uint8Array): string {
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function bytesOfHex(hex: string): Uint8Array {
  assert.equal(hex.length % 2, 0);
  const bytes = new Uint8Array(hex.length / 2);
  for (let index = 0; index < bytes.length; index += 1) {
    bytes[index] = Number.parseInt(hex.slice(index * 2, index * 2 + 2), 16);
  }
  return bytes;
}

function treeToJson(tree: Tree): JsonValue {
  switch (tree.t) {
    case "null":
      return { kind: "null" };
    case "true":
      return { kind: "bool", value: true };
    case "false":
      return { kind: "bool", value: false };
    case "string":
      return { kind: "string", value: tree.v as string };
    case "number":
      return { kind: "number", notation: tree.v as string };
    case "array":
      return { kind: "array", items: (tree.v as Tree[]).map(treeToJson) };
    case "object":
      return {
        kind: "object",
        fields: (tree.v as [string, Tree][]).map(([key, child]) => [key, treeToJson(child)]),
      };
    default:
      throw new Error(`unknown tree kind ${tree.t}`);
  }
}

function jsonToTree(value: JsonValue): Json {
  switch (value.kind) {
    case "null":
      return { t: "null" };
    case "bool":
      return { t: value.value ? "true" : "false" };
    case "number":
      return { t: "number", v: value.notation };
    case "string":
      return { t: "string", v: value.value };
    case "array":
      return { t: "array", v: value.items.map(jsonToTree) };
    case "object":
      return {
        t: "object",
        v: value.fields.map(([key, child]) => [key, jsonToTree(child)]),
      };
  }
}

function fieldsJson(condition: EncodingCondition): Json {
  switch (condition.kind) {
    case "numberNotCanonical":
      return { path: condition.path };
    case "duplicateKey":
      return { path: condition.path, key: condition.key };
    case "notCanonical":
    case "residualsNotNormalized":
      return { expected: hexOf(condition.expected), actual: hexOf(condition.actual) };
    case "parse":
      return {};
    case "missingField":
    case "unknownField":
      return { field: condition.field };
    case "unexpectedShape":
      return { field: condition.field, expected: condition.expected, actual: condition.actual };
    case "messageTooLong":
      return { length: String(condition.length), maximum: String(condition.maximum) };
  }
}

function failureJson(failure: EncodingFailure): Json {
  return {
    operation: failure.operation,
    condition: conditionName(failure),
    fields: fieldsJson(failure.condition),
    contributing: failure.contributing.map(failureJson),
  };
}

function field(value: unknown, key: string): unknown {
  return (value as { readonly [key: string]: unknown })[key];
}

function wireOf(input: unknown): CertificateWire {
  const source = field(input, "source");
  const digests = new Map<string, ProjectionDigestWire>();
  for (const [name, body] of field(input, "digests") as [string, unknown][]) {
    const [kind, scopeName] = field(body, "scope") as [string, string];
    const scope: DigestScope =
      kind === "within_runtime"
        ? { kind: "withinRuntime", name: scopeName }
        : { kind: "crossLanguage", name: scopeName };
    digests.set(name, { digest: field(body, "digest") as string, scope });
  }
  return new CertificateWire({
    ruleRevision: field(input, "rule_revision") as string,
    source: {
      identity: field(source, "identity") as string,
      revision: field(source, "revision") as string,
    },
    coordinate: treeToJson(field(input, "coordinate") as Tree),
    digests,
    residuals: (field(input, "residuals") as Tree[]).map(treeToJson),
    observations: treeToJson(field(input, "observations") as Tree),
    evidence: treeToJson(field(input, "evidence") as Tree),
  });
}

function certificateOutcome(wire: CertificateWire): Result<Json, EncodingFailure> {
  const value = wire.toValue();
  if (!value.ok) return value;
  const bytes = wire.canonicalBytes();
  if (!bytes.ok) return bytes;
  const digest = wire.digest();
  if (!digest.ok) return digest;
  return {
    ok: true,
    value: { value: jsonToTree(value.value), bytes: hexOf(bytes.value), digest: digest.value },
  };
}

function run(op: string, input: unknown): Result<Json, EncodingFailure> {
  switch (op) {
    case "canonical_bytes": {
      const bytes = canonicalBytes(treeToJson(input as Tree));
      return bytes.ok ? { ok: true, value: { bytes: hexOf(bytes.value) } } : bytes;
    }
    case "decode_canonical": {
      const value = decodeCanonical(bytesOfHex(field(input, "bytes") as string));
      return value.ok ? { ok: true, value: { value: jsonToTree(value.value) } } : value;
    }
    case "normalize_residuals": {
      const values = normalizeResiduals((field(input, "residuals") as Tree[]).map(treeToJson));
      return values.ok ? { ok: true, value: { values: values.value.map(jsonToTree) } } : values;
    }
    case "sha256_hex": {
      const hex = sha256Hex(bytesOfHex(field(input, "bytes") as string));
      return hex.ok ? { ok: true, value: { hex: hex.value } } : hex;
    }
    case "certificate_from_value": {
      const wire = CertificateWire.fromValue(treeToJson(input as Tree));
      return wire.ok ? certificateOutcome(wire.value) : wire;
    }
    case "certificate_to_value":
      return certificateOutcome(wireOf(input));
    default:
      throw new Error(`unknown operation ${op}`);
  }
}

function outcomeOf(row: CaseRow): OutcomeRow {
  const result = run(row.op, row.input);
  return result.ok
    ? { name: row.name, ok: result.value }
    : { name: row.name, failure: failureJson(result.error) };
}

function conditionsIn(failure: Json, found: Set<string>): void {
  found.add(field(failure, "condition") as string);
  for (const inner of field(failure, "contributing") as Json[]) conditionsIn(inner, found);
}

const cases = JSON.parse(readFileSync(CASES_URL, "utf8")) as CaseRow[];
const expected = JSON.parse(readFileSync(OUTCOMES_URL, "utf8")) as OutcomeRow[];

describe("canonical encoding comparison", () => {
  it("compares every case with the Rust outcomes", () => {
    assert.equal(cases.length, 2196);
    assert.equal(cases.length, expected.length);
    const differences = cases.filter((row, index) => !isDeepStrictEqual(outcomeOf(row), expected[index]));
    console.error(`canonical-encoding compared=${cases.length} diff=${differences.length}`);
    if (differences.length > 0) {
      console.error(
        `first differences: ${differences
          .slice(0, 10)
          .map((row) => row.name)
          .join(", ")}`,
      );
    }
    assert.equal(differences.length, 0);
  });

  it("has unique names, in the same order as the outcomes, and every condition", () => {
    const names = cases.map((row) => row.name);
    assert.equal(new Set(names).size, names.length);
    assert.deepEqual(
      names,
      expected.map((row) => row.name),
    );
    const found = new Set<string>();
    let successes = 0;
    for (const row of expected) {
      if (row.ok !== undefined) successes += 1;
      if (row.failure !== undefined) conditionsIn(row.failure, found);
    }
    assert.ok(successes > 0);
    assert.deepEqual(
      [...found].sort(),
      [
        "duplicate_key",
        "missing_field",
        "not_canonical",
        "number_not_canonical",
        "parse_failed",
        "residuals_not_normalized",
        "unexpected_shape",
        "unknown_field",
      ],
    );
  });
});
