import {
  CertificateWire,
  type DigestScope,
  type EncodingFailure,
  type JsonValue,
  type ProjectionDigestWire,
  type Result,
} from "../src/index.ts";

export const nul: JsonValue = { kind: "null" };

export function text(value: string): JsonValue {
  return { kind: "string", value };
}

export function flag(value: boolean): JsonValue {
  return { kind: "bool", value };
}

export function num(notation: string): JsonValue {
  return { kind: "number", notation };
}

export function arr(...items: JsonValue[]): JsonValue {
  return { kind: "array", items };
}

export function obj(...fields: [string, JsonValue][]): JsonValue {
  return { kind: "object", fields };
}

export function unwrap<T>(result: Result<T, EncodingFailure>): T {
  if (!result.ok) throw new Error(`unexpected failure: ${JSON.stringify(result.error)}`);
  return result.value;
}

export function failureOf<T>(result: Result<T, EncodingFailure>): EncodingFailure {
  if (result.ok) throw new Error("a failure was expected");
  return result.error;
}

export function utf8(value: string): Uint8Array {
  return new TextEncoder().encode(value);
}

export function utf8Text(bytes: Uint8Array): string {
  return new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(bytes);
}

export function indexOfText(haystack: Uint8Array, needle: string): number {
  return Buffer.from(haystack).indexOf(Buffer.from(needle, "utf8"));
}

export function projectionDigest(fill: string, scope?: DigestScope): ProjectionDigestWire {
  return {
    digest: fill.repeat(64),
    scope: scope ?? { kind: "withinRuntime", name: "typescript" },
  };
}

export function certificate(
  residuals: readonly JsonValue[],
  digests: ReadonlyMap<string, ProjectionDigestWire> = new Map(),
): CertificateWire {
  return new CertificateWire({
    ruleRevision: "r",
    source: { identity: "s", revision: "v" },
    coordinate: nul,
    digests,
    residuals,
    observations: nul,
    evidence: nul,
  });
}

export function withField(
  value: JsonValue,
  key: string,
  replacement: JsonValue,
): JsonValue {
  if (value.kind !== "object") return value;
  return {
    kind: "object",
    fields: value.fields.map(([name, child]) => [name, name === key ? replacement : child]),
  };
}

export function withExtra(value: JsonValue, key: string, extra: JsonValue): JsonValue {
  if (value.kind !== "object") return value;
  return { kind: "object", fields: [...value.fields, [key, extra]] };
}
