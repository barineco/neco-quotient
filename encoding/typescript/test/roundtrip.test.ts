import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { CertificateWire, canonicalBytes, decodeCanonical, type ProjectionDigestWire } from "../src/index.ts";
import { arr, flag, nul, obj, text, unwrap } from "./support.ts";

function sample(digests?: Map<string, ProjectionDigestWire>): CertificateWire {
  return new CertificateWire({
    ruleRevision: "rule-r1",
    source: { identity: "source-a", revision: "rev-1" },
    coordinate: obj(["axis", text("a")], ["zone", arr(nul, flag(true))]),
    digests:
      digests ??
      new Map<string, ProjectionDigestWire>([
        ["graph", { digest: "0".repeat(64), scope: { kind: "withinRuntime", name: "typescript" } }],
        ["metadata", { digest: "f".repeat(64), scope: { kind: "crossLanguage", name: "scheme-1" } }],
      ]),
    residuals: [obj(["a", text("1")], ["b", text("2")])],
    observations: obj(["count", text("2")], ["unit", text("m")]),
    evidence: arr(obj(["id", text("e1")], ["kind", text("k")])),
  });
}

describe("roundtrip", () => {
  it("certificate_survives_value_and_bytes_roundtrip", () => {
    const original = sample();
    const bytes = unwrap(canonicalBytes(unwrap(original.toValue())));
    const decoded = unwrap(decodeCanonical(bytes));
    const restored = unwrap(CertificateWire.fromValue(decoded));
    assert.deepEqual(restored, original);
  });

  it("unsorted_coordinate_keys_survive_bytes_roundtrip", () => {
    const original = new CertificateWire({
      ...sample(),
      coordinate: obj(["zeta", text("z")], ["alpha", text("a")]),
    });
    const bytes = unwrap(original.canonicalBytes());
    const decoded = unwrap(decodeCanonical(bytes));
    const restored = unwrap(CertificateWire.fromValue(decoded));
    assert.deepEqual(unwrap(restored.canonicalBytes()), bytes);
  });

  it("digest_map_survives_roundtrip_with_each_scope_kind", () => {
    const original = sample();
    const bytes = unwrap(original.canonicalBytes());
    const restored = unwrap(CertificateWire.fromValue(unwrap(decodeCanonical(bytes))));
    assert.equal(restored.digests.size, 2);
    assert.deepEqual(restored.digests.get("metadata"), original.digests.get("metadata"));
    assert.deepEqual(restored.digests.get("graph"), original.digests.get("graph"));
  });

  it("absent_projection_name_is_not_invented_by_roundtrip", () => {
    const digests = new Map(sample().digests);
    digests.delete("metadata");
    const original = sample(digests);
    const restored = unwrap(
      CertificateWire.fromValue(unwrap(decodeCanonical(unwrap(original.canonicalBytes())))),
    );
    assert.equal(restored.digests.size, 1);
    assert.equal(restored.digests.has("metadata"), false);
  });
});
