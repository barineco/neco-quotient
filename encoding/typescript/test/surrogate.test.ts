import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  CertificateWire,
  canonicalBytes,
  conditionName,
  normalizeResiduals,
  type JsonValue,
} from "../src/index.ts";
import { arr, certificate, failureOf, obj, text, unwrap } from "./support.ts";

const LONE_HIGH = "a\ud83d";
const LONE_LOW = "\ude00b";

function assertParseFailed(operation: string, failure: ReturnType<typeof failureOf>): void {
  assert.equal(failure.operation, operation);
  assert.equal(conditionName(failure), "parse_failed");
}

describe("surrogate", () => {
  it("canonical_bytes_rejects_unpaired_surrogate_in_a_string_value", () => {
    for (const value of [LONE_HIGH, LONE_LOW, "\ud83d\ud83d"]) {
      assertParseFailed("canonical_bytes", failureOf(canonicalBytes(text(value))));
    }
  });

  it("canonical_bytes_rejects_unpaired_surrogate_in_an_object_key_and_nested_position", () => {
    assertParseFailed("canonical_bytes", failureOf(canonicalBytes(obj([LONE_HIGH, text("v")]))));
    assertParseFailed(
      "canonical_bytes",
      failureOf(canonicalBytes(arr(obj(["k", arr(text(LONE_LOW))])))),
    );
  });

  it("canonical_bytes_accepts_a_paired_surrogate", () => {
    assert.equal(unwrap(canonicalBytes(text("😀"))).length, 6);
  });

  it("normalize_residuals_rejects_unpaired_surrogate", () => {
    assertParseFailed(
      "normalize_residuals",
      failureOf(normalizeResiduals([text("ok"), obj([LONE_HIGH, text("v")])])),
    );
  });

  it("to_value_rejects_unpaired_surrogate_in_every_string_position", () => {
    const base = certificate([]);
    const bad: JsonValue = text(LONE_HIGH);
    const variants: CertificateWire[] = [
      new CertificateWire({ ...base, ruleRevision: LONE_LOW }),
      new CertificateWire({ ...base, source: { identity: LONE_HIGH, revision: "v" } }),
      new CertificateWire({ ...base, source: { identity: "s", revision: LONE_HIGH } }),
      new CertificateWire({ ...base, coordinate: bad }),
      new CertificateWire({ ...base, observations: arr(bad) }),
      new CertificateWire({ ...base, evidence: obj([LONE_LOW, bad]) }),
      new CertificateWire({ ...base, residuals: [bad] }),
      new CertificateWire({
        ...base,
        digests: new Map([
          [LONE_HIGH, { digest: "a", scope: { kind: "withinRuntime", name: "t" } }],
        ]),
      }),
      new CertificateWire({
        ...base,
        digests: new Map([
          ["p", { digest: LONE_HIGH, scope: { kind: "withinRuntime", name: "t" } }],
        ]),
      }),
      new CertificateWire({
        ...base,
        digests: new Map([
          ["p", { digest: "a", scope: { kind: "crossLanguage", name: LONE_LOW } }],
        ]),
      }),
    ];
    for (const wire of variants) {
      assertParseFailed("to_value", failureOf(wire.toValue()));
      assertParseFailed("canonical_bytes", failureOf(wire.canonicalBytes()));
      assert.equal(failureOf(wire.digest()).operation, "digest");
    }
  });
});
