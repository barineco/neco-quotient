import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  CertificateWire,
  canonicalBytes,
  conditionName,
  decodeCanonical,
  type EncodingFailure,
  type JsonValue,
} from "../src/index.ts";
import {
  arr,
  certificate,
  failureOf,
  nul,
  num,
  obj,
  text,
  unwrap,
  utf8,
  withExtra,
  withField,
} from "./support.ts";

function digestValue(fill: string): JsonValue {
  return obj(
    ["digest", text(fill.repeat(64))],
    ["scope", obj(["within_runtime", text("typescript")])],
  );
}

function baseValue(): JsonValue {
  return unwrap(certificate([]).toValue());
}

function fromValueFailure(value: JsonValue): EncodingFailure {
  return failureOf(CertificateWire.fromValue(value));
}

function assertNumberRejectedByFromValue(value: JsonValue): void {
  const failure = fromValueFailure(value);
  assert.equal(failure.operation, "from_value");
  assert.equal(failure.contributing[0]?.condition.kind, "numberNotCanonical");
}

describe("invalid", () => {
  it("number_is_rejected", () => {
    assert.equal(conditionName(failureOf(canonicalBytes(num("1")))), "number_not_canonical");
    const nested = obj(["n", num("2.5")]);
    const failure = failureOf(canonicalBytes(nested));
    assert.equal(conditionName(failure), "number_not_canonical");
    assert.deepEqual(failure.condition, { kind: "numberNotCanonical", path: "$.n" });
  });

  it("duplicate_key_is_rejected", () => {
    const failure = failureOf(canonicalBytes(obj(["a", text("x")], ["a", text("y")])));
    assert.equal(failure.condition.kind, "duplicateKey");
    assert.equal(failure.condition.kind === "duplicateKey" && failure.condition.key, "a");
  });

  it("number_in_decoded_bytes_is_rejected", () => {
    assert.equal(conditionName(failureOf(decodeCanonical(utf8('{"n":1}')))), "number_not_canonical");
  });

  it("non_canonical_escape_is_rejected", () => {
    assert.equal(conditionName(failureOf(decodeCanonical(utf8('{"a":"\\u0041"}')))), "not_canonical");
  });

  it("duplicate_key_is_rejected_by_decode", () => {
    assert.equal(conditionName(failureOf(decodeCanonical(utf8('{"a":"x","a":"y"}')))), "duplicate_key");
  });

  it("whitespace_is_not_canonical", () => {
    assert.equal(conditionName(failureOf(decodeCanonical(utf8('{ "a":"b"}')))), "not_canonical");
  });

  it("unsorted_keys_are_not_canonical", () => {
    assert.equal(conditionName(failureOf(decodeCanonical(utf8('{"b":"x","a":"y"}')))), "not_canonical");
  });

  it("missing_field_is_reported", () => {
    const value = obj(
      ["rule_revision", text("r")],
      ["source", obj(["identity", text("s")], ["revision", text("v")])],
      ["coordinate", nul],
      ["digests", obj()],
      ["residuals", arr()],
      ["evidence", nul],
    );
    const failure = fromValueFailure(value);
    assert.equal(failure.operation, "from_value");
    assert.deepEqual(failure.condition, { kind: "missingField", field: "observations" });
  });

  it("unknown_field_is_rejected_by_from_value", () => {
    const failure = fromValueFailure(withExtra(baseValue(), "extra", nul));
    assert.deepEqual(failure.condition, { kind: "unknownField", field: "extra" });
  });

  it("unexpected_shape_reports_observed_kind", () => {
    const failure = fromValueFailure(withField(baseValue(), "rule_revision", num("1")));
    assert.equal(failure.operation, "from_value");
    assert.equal(failure.condition.kind === "unexpectedShape" && failure.condition.actual, "number");
  });

  it("non_normal_residuals_are_rejected_by_to_value", () => {
    const unsorted = [obj(["b", text("2")]), obj(["a", text("1")])];
    assert.equal(conditionName(failureOf(certificate(unsorted).toValue())), "residuals_not_normalized");
  });

  it("duplicate_key_certificate_is_rejected_by_from_value", () => {
    const failure = fromValueFailure(withExtra(baseValue(), "rule_revision", text("other")));
    assert.equal(failure.operation, "from_value");
    assert.equal(failure.condition.kind === "duplicateKey" && failure.condition.key, "rule_revision");
  });

  it("non_normal_residuals_are_rejected_by_from_value", () => {
    const value = withField(baseValue(), "residuals", arr(obj(["b", text("2")]), obj(["a", text("1")])));
    const failure = fromValueFailure(value);
    assert.equal(failure.operation, "from_value");
    assert.equal(failure.condition.kind, "residualsNotNormalized");
  });

  it("number_in_coordinate_is_rejected_by_from_value", () => {
    const failure = fromValueFailure(withField(baseValue(), "coordinate", obj(["n", num("2.5")])));
    assert.equal(failure.operation, "from_value");
    assert.equal(failure.condition.kind, "numberNotCanonical");
  });

  it("digests_as_array_are_rejected_by_from_value", () => {
    const entry = obj(
      ["digest", text("a".repeat(64))],
      ["projection", text("p1")],
      ["scope", obj(["within_runtime", text("typescript")])],
    );
    const failure = fromValueFailure(withField(baseValue(), "digests", arr(entry)));
    assert.equal(failure.operation, "from_value");
    assert.deepEqual(failure.condition, {
      kind: "unexpectedShape",
      field: "digests",
      expected: "object",
      actual: "array",
    });
  });

  it("duplicate_digest_name_is_rejected_before_map_conversion", () => {
    const digests = obj(["p1", digestValue("a")], ["p1", digestValue("b")]);
    const failure = fromValueFailure(withField(baseValue(), "digests", digests));
    assert.equal(failure.operation, "from_value");
    assert.deepEqual(failure.condition, { kind: "duplicateKey", path: "digests", key: "p1" });
  });

  it("projection_field_inside_a_digest_entry_is_rejected", () => {
    const entry = withExtra(digestValue("a"), "projection", text("p1"));
    const failure = fromValueFailure(withField(baseValue(), "digests", obj(["p1", entry])));
    assert.deepEqual(failure.condition, { kind: "unknownField", field: "projection" });
  });

  it("digest_entry_without_scope_is_reported_as_missing", () => {
    const entry = obj(["digest", text("a".repeat(64))]);
    const failure = fromValueFailure(withField(baseValue(), "digests", obj(["p1", entry])));
    assert.deepEqual(failure.condition, { kind: "missingField", field: "scope" });
  });

  it("digest_scope_with_two_kinds_is_rejected", () => {
    const scope = obj(["within_runtime", text("typescript")], ["cross_language", text("sha256")]);
    const entry = obj(["digest", text("a".repeat(64))], ["scope", scope]);
    const failure = fromValueFailure(withField(baseValue(), "digests", obj(["p1", entry])));
    assert.equal(failure.condition.kind === "unexpectedShape" && failure.condition.field, "scope");
  });

  it("number_in_observations_is_rejected_by_from_value", () => {
    assertNumberRejectedByFromValue(withField(baseValue(), "observations", obj(["n", num("2.5")])));
  });

  it("number_in_evidence_is_rejected_by_from_value", () => {
    assertNumberRejectedByFromValue(withField(baseValue(), "evidence", arr(num("1"))));
  });

  it("number_in_residual_is_rejected_by_from_value", () => {
    assertNumberRejectedByFromValue(withField(baseValue(), "residuals", arr(obj(["n", num("1")]))));
  });

  it("number_in_coordinate_fails_canonical_bytes_and_digest", () => {
    const wire = new CertificateWire({ ...certificate([]), coordinate: obj(["n", num("2.5")]) });
    const bytesFailure = failureOf(wire.canonicalBytes());
    assert.equal(bytesFailure.operation, "canonical_bytes");
    assert.ok(bytesFailure.contributing.length > 0);
    const digestFailure = failureOf(wire.digest());
    assert.equal(digestFailure.operation, "digest");
  });

  it("invalid_utf8_bom_and_trailing_bytes_are_parse_failed", () => {
    const rejected: Uint8Array[] = [
      new Uint8Array(),
      new Uint8Array([0x22, 0xff, 0x22]),
      new Uint8Array([0xef, 0xbb, 0xbf, 0x6e, 0x75, 0x6c, 0x6c]),
      utf8("nullx"),
      utf8("01"),
      utf8("1."),
      utf8("+1"),
      utf8("NaN"),
      utf8("[1,]"),
      utf8('"\\ud83d"'),
      utf8('"\\ude00"'),
    ];
    for (const bytes of rejected) {
      const failure = failureOf(decodeCanonical(bytes));
      assert.equal(conditionName(failure), "parse_failed", JSON.stringify(Array.from(bytes)));
    }
  });

  it("decode_depth_limit_matches_the_reference_parser", () => {
    const nested = (depth: number, shape: "array" | "object" | "alternating"): string => {
      let inner: string | undefined;
      for (let level = depth; level >= 1; level -= 1) {
        const isArray = shape === "array" || (shape === "alternating" && level % 2 === 1);
        if (isArray) inner = `[${inner ?? ""}]`;
        else inner = inner === undefined ? "{}" : `{"a":${inner}}`;
      }
      return inner ?? "";
    };
    for (const shape of ["array", "object", "alternating"] as const) {
      const accepted = decodeCanonical(utf8(nested(128, shape)));
      assert.equal(accepted.ok, true, `${shape} at depth 128`);
      const failure = failureOf(decodeCanonical(utf8(nested(129, shape))));
      assert.equal(conditionName(failure), "parse_failed", `${shape} at depth 129`);
    }
  });

  it("paired_surrogate_escape_is_read_and_not_canonical", () => {
    assert.equal(conditionName(failureOf(decodeCanonical(utf8('"\\ud83d\\ude00"')))), "not_canonical");
  });
});
