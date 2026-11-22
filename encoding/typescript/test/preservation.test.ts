import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  CertificateWire,
  canonicalBytes,
  decodeCanonical,
  normalizeResiduals,
  type DigestScope,
  type JsonValue,
  type ProjectionDigestWire,
} from "../src/index.ts";
import { arr, certificate, obj, text, unwrap, utf8 } from "./support.ts";

function digest(fill: string): ProjectionDigestWire {
  return { digest: fill.repeat(64), scope: { kind: "withinRuntime", name: "typescript" } };
}

describe("preservation", () => {
  it("decode_then_encode_preserves_bytes", () => {
    const bytes = utf8('{"a":["x",null,true],"b":{"c":"d"}}');
    const decoded = unwrap(decodeCanonical(bytes));
    assert.deepEqual(unwrap(canonicalBytes(decoded)), bytes);
  });

  it("digest_names_are_read_from_object_keys_in_any_input_order", () => {
    const entry = (fill: string, scope: DigestScope = { kind: "withinRuntime", name: "typescript" }) =>
      obj(["digest", text(fill.repeat(64))], ["scope", obj([scope.kind === "withinRuntime" ? "within_runtime" : "cross_language", text(scope.name)])]);
    const forward = obj(["p1", entry("a")], ["p2", entry("b")], ["p3", entry("c")]);
    const reversed = obj(["p3", entry("c")], ["p2", entry("b")], ["p1", entry("a")]);

    const base = unwrap(certificate([]).toValue());
    const withDigests = (digests: JsonValue): JsonValue =>
      base.kind === "object"
        ? { kind: "object", fields: base.fields.map(([name, child]) => [name, name === "digests" ? digests : child]) }
        : base;

    const first = unwrap(CertificateWire.fromValue(withDigests(forward)));
    const second = unwrap(CertificateWire.fromValue(withDigests(reversed)));
    assert.deepEqual(first, second);
    assert.deepEqual(unwrap(first.canonicalBytes()), unwrap(second.canonicalBytes()));
    assert.equal(unwrap(first.digest()), unwrap(second.digest()));
  });

  it("projection_digest_map_insertion_order_does_not_change_digest", () => {
    const one = certificate([], new Map([["p1", digest("a")], ["p3", digest("c")], ["p2", digest("b")]]));
    const two = certificate([], new Map([["p3", digest("c")], ["p2", digest("b")], ["p1", digest("a")]]));
    assert.deepEqual(unwrap(one.canonicalBytes()), unwrap(two.canonicalBytes()));
    assert.equal(unwrap(one.digest()), unwrap(two.digest()));
  });

  it("residual_order_does_not_change_digest", () => {
    const first = obj(["x", text("1")], ["y", text("2")]);
    const firstPermuted = obj(["y", text("2")], ["x", text("1")]);
    const second = arr(text("z"));

    const one = certificate(unwrap(normalizeResiduals([first, second, firstPermuted])));
    const two = certificate(unwrap(normalizeResiduals([second, firstPermuted, first])));

    assert.deepEqual(unwrap(one.canonicalBytes()), unwrap(two.canonicalBytes()));
    assert.equal(unwrap(one.digest()), unwrap(two.digest()));
  });

  it("digest_object_bytes_are_canonical_without_renormalization", () => {
    const wire = certificate([], new Map([["p2", digest("b")], ["p1", digest("a")]]));
    const bytes = unwrap(wire.canonicalBytes());
    const decoded = unwrap(decodeCanonical(bytes));
    assert.deepEqual(unwrap(canonicalBytes(decoded)), bytes);
  });

  it("normalize_residuals_is_idempotent", () => {
    const input = [
      obj(["y", text("2")], ["x", text("1")]),
      arr(text("z")),
      obj(["x", text("1")], ["y", text("2")]),
    ];
    const once = unwrap(normalizeResiduals(input));
    const twice = unwrap(normalizeResiduals(once));
    assert.deepEqual(once, twice);
  });

  it("normalize_residuals_is_order_independent", () => {
    const first = obj(["x", text("1")], ["y", text("2")]);
    const firstPermuted = obj(["y", text("2")], ["x", text("1")]);
    const second = obj(["k", text("v")]);
    const one = unwrap(normalizeResiduals([first, second, firstPermuted]));
    const two = unwrap(normalizeResiduals([second, firstPermuted, first]));
    assert.deepEqual(one, two);
  });

  it("normalize_residuals_removes_duplicates", () => {
    const first = obj(["x", text("1")], ["y", text("2")]);
    const firstPermuted = obj(["y", text("2")], ["x", text("1")]);
    const second = arr(text("z"));
    assert.equal(unwrap(normalizeResiduals([first, second, firstPermuted])).length, 2);
  });

  it("digest_map_insertion_order_does_not_change_wire_bytes", () => {
    const one = new Map([["p1", digest("a")], ["p2", digest("b")], ["p3", digest("c")]]);
    const two = new Map([["p3", digest("c")], ["p1", digest("a")], ["p2", digest("b")]]);
    const first = certificate([], one);
    const second = certificate([], two);
    assert.deepEqual(unwrap(first.canonicalBytes()), unwrap(second.canonicalBytes()));
    assert.equal(unwrap(first.digest()), unwrap(second.digest()));

    const changed = certificate([], new Map([...one, ["p2", digest("d")]]));
    assert.notDeepEqual(unwrap(changed.canonicalBytes()), unwrap(second.canonicalBytes()));
  });

  it("scope_difference_for_same_name_changes_wire_bytes", () => {
    const within = digest("a");
    const cross: ProjectionDigestWire = {
      digest: "a".repeat(64),
      scope: { kind: "crossLanguage", name: "scheme-1" },
    };
    const one = certificate([], new Map([["p1", within]]));
    const two = certificate([], new Map([["p1", cross]]));
    assert.notDeepEqual(unwrap(one.canonicalBytes()), unwrap(two.canonicalBytes()));
  });
});
