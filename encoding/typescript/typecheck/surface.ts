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
  type SourceRefWire,
} from "../src/index.ts";

const scope: DigestScope = { kind: "withinRuntime", name: "typescript" };
const digest: ProjectionDigestWire = { digest: "0".repeat(64), scope };
const source: SourceRefWire = { identity: "source", revision: "r1" };
const wire = new CertificateWire({
  ruleRevision: "rule",
  source,
  coordinate: { kind: "null" },
  digests: new Map([["graph", digest]]),
  residuals: [],
  observations: { kind: "null" },
  evidence: { kind: "null" },
});

const encoded: Result<Uint8Array, EncodingFailure> = wire.canonicalBytes();
const digestText: Result<string, EncodingFailure> = wire.digest();
const value: Result<JsonValue, EncodingFailure> = wire.toValue();
const restored: Result<CertificateWire, EncodingFailure> = value.ok
  ? CertificateWire.fromValue(value.value)
  : value;
const decoded: Result<JsonValue, EncodingFailure> = encoded.ok
  ? decodeCanonical(encoded.value)
  : encoded;
const normalized: Result<JsonValue[], EncodingFailure> = normalizeResiduals([]);
const hex: Result<string, EncodingFailure> = sha256Hex(new Uint8Array());
const direct: Result<Uint8Array, EncodingFailure> = canonicalBytes({ kind: "string", value: "a" });

export function describe(condition: EncodingCondition): string {
  switch (condition.kind) {
    case "numberNotCanonical":
      return condition.path;
    case "duplicateKey":
      return condition.key;
    case "notCanonical":
    case "residualsNotNormalized":
      return String(condition.expected.length + condition.actual.length);
    case "parse":
      return condition.message;
    case "missingField":
    case "unknownField":
      return condition.field;
    case "unexpectedShape":
      return condition.expected;
    case "messageTooLong":
      return String(condition.maximum);
  }
}

export function names(): readonly unknown[] {
  const failure = direct.ok ? null : direct.error;
  return [
    restored,
    decoded,
    normalized,
    hex,
    digestText,
    failure === null ? null : conditionName(failure),
  ];
}
