import {
  canonicalBytes,
  compareBytes,
  isWellFormedValue,
  normalizeValue,
  sortedFields,
  surrogateCondition,
} from "./canonical.ts";
import { sha256Hex } from "./digest.ts";
import type { EncodingFailure } from "./failure.ts";
import { newFailure, wrapFailure } from "./failure.ts";
import type { JsonValue } from "./json.ts";
import { err, ok, type Result } from "./result.ts";

const RULE_REVISION = "rule_revision";
const SOURCE = "source";
const IDENTITY = "identity";
const REVISION = "revision";
const COORDINATE = "coordinate";
const DIGESTS = "digests";
const DIGEST = "digest";
const SCOPE = "scope";
const WITHIN_RUNTIME = "within_runtime";
const CROSS_LANGUAGE = "cross_language";
const RESIDUALS = "residuals";
const OBSERVATIONS = "observations";
const EVIDENCE = "evidence";

const FROM_VALUE = "from_value";
const TO_VALUE = "to_value";

type Field = readonly [string, JsonValue];

export type DigestScope =
  | { readonly kind: "withinRuntime"; readonly name: string }
  | { readonly kind: "crossLanguage"; readonly name: string };

export type ProjectionDigestWire = {
  readonly digest: string;
  readonly scope: DigestScope;
};

export type SourceRefWire = {
  readonly identity: string;
  readonly revision: string;
};

class Abort {
  readonly failure: EncodingFailure;

  constructor(failure: EncodingFailure) {
    this.failure = failure;
  }
}

export class CertificateWire {
  readonly ruleRevision: string;
  readonly source: SourceRefWire;
  readonly coordinate: JsonValue;
  readonly digests: ReadonlyMap<string, ProjectionDigestWire>;
  readonly residuals: readonly JsonValue[];
  readonly observations: JsonValue;
  readonly evidence: JsonValue;

  constructor(
    fields: Pick<
      CertificateWire,
      | "ruleRevision"
      | "source"
      | "coordinate"
      | "digests"
      | "residuals"
      | "observations"
      | "evidence"
    >,
  ) {
    this.ruleRevision = fields.ruleRevision;
    this.source = fields.source;
    this.coordinate = fields.coordinate;
    this.digests = fields.digests;
    this.residuals = fields.residuals;
    this.observations = fields.observations;
    this.evidence = fields.evidence;
  }

  toValue(): Result<JsonValue, EncodingFailure> {
    if (!this.isWellFormed()) return err(newFailure(TO_VALUE, surrogateCondition()));
    const normalized = requireNormalizedResiduals(this.residuals, TO_VALUE);
    if (!normalized.ok) return normalized;
    return ok(
      object([
        [RULE_REVISION, string(this.ruleRevision)],
        [SOURCE, sourceToValue(this.source)],
        [COORDINATE, this.coordinate],
        [DIGESTS, digestsToValue(this.digests)],
        [RESIDUALS, { kind: "array", items: this.residuals }],
        [OBSERVATIONS, this.observations],
        [EVIDENCE, this.evidence],
      ]),
    );
  }

  static fromValue(value: JsonValue): Result<CertificateWire, EncodingFailure> {
    try {
      return ok(fromValueOrAbort(value));
    } catch (error) {
      if (error instanceof Abort) return err(error.failure);
      throw error;
    }
  }

  canonicalBytes(): Result<Uint8Array, EncodingFailure> {
    const value = this.toValue();
    if (!value.ok) return err(wrapFailure("canonical_bytes", value.error));
    const bytes = canonicalBytes(value.value);
    if (!bytes.ok) return err(wrapFailure("canonical_bytes", bytes.error));
    return bytes;
  }

  digest(): Result<string, EncodingFailure> {
    const bytes = this.canonicalBytes();
    if (!bytes.ok) return err(wrapFailure("digest", bytes.error));
    const hex = sha256Hex(bytes.value);
    if (!hex.ok) return err(wrapFailure("digest", hex.error));
    return hex;
  }

  private isWellFormed(): boolean {
    const strings = [this.ruleRevision, this.source.identity, this.source.revision];
    for (const [name, digest] of this.digests) {
      strings.push(name, digest.digest, digest.scope.name);
    }
    return (
      strings.every((text) => text.isWellFormed()) &&
      [this.coordinate, this.observations, this.evidence, ...this.residuals].every(
        isWellFormedValue,
      )
    );
  }
}

export function normalizeResiduals(
  residuals: readonly JsonValue[],
): Result<JsonValue[], EncodingFailure> {
  const keyed: { readonly bytes: Uint8Array; readonly value: JsonValue }[] = [];
  for (const residual of residuals) {
    if (!isWellFormedValue(residual)) {
      return err(newFailure("normalize_residuals", surrogateCondition()));
    }
    const normalized = normalizeValue(residual);
    if (!normalized.ok) return err(newFailure("normalize_residuals", normalized.error));
    const bytes = canonicalBytes(normalized.value);
    if (!bytes.ok) return err(wrapFailure("normalize_residuals", bytes.error));
    keyed.push({ bytes: bytes.value, value: normalized.value });
  }
  keyed.sort((left, right) => compareBytes(left.bytes, right.bytes));
  const kept = keyed.filter(
    (entry, index) => index === 0 || compareBytes((keyed[index - 1] as typeof entry).bytes, entry.bytes) !== 0,
  );
  return ok(kept.map((entry) => entry.value));
}

function string(value: string): JsonValue {
  return { kind: "string", value };
}

function object(fields: readonly Field[]): JsonValue {
  return { kind: "object", fields };
}

function sameValue(left: JsonValue, right: JsonValue): boolean {
  switch (left.kind) {
    case "null":
      return right.kind === "null";
    case "bool":
      return right.kind === "bool" && left.value === right.value;
    case "string":
      return right.kind === "string" && left.value === right.value;
    case "number":
      return right.kind === "number" && left.notation === right.notation;
    case "array":
      return (
        right.kind === "array" &&
        left.items.length === right.items.length &&
        left.items.every((item, index) => sameValue(item, right.items[index] as JsonValue))
      );
    case "object":
      return (
        right.kind === "object" &&
        left.fields.length === right.fields.length &&
        left.fields.every(
          ([key, child], index) =>
            key === (right.fields[index] as Field)[0] &&
            sameValue(child, (right.fields[index] as Field)[1]),
        )
      );
  }
}

function requireNormalizedResiduals(
  residuals: readonly JsonValue[],
  operation: string,
): Result<null, EncodingFailure> {
  const normalized = normalizeResiduals(residuals);
  if (!normalized.ok) return err(wrapFailure(operation, normalized.error));
  if (
    normalized.value.length === residuals.length &&
    normalized.value.every((item, index) => sameValue(item, residuals[index] as JsonValue))
  ) {
    return ok(null);
  }
  const expected = canonicalBytes({ kind: "array", items: normalized.value });
  if (!expected.ok) return err(wrapFailure(operation, expected.error));
  const actual = canonicalBytes({ kind: "array", items: residuals });
  if (!actual.ok) return err(wrapFailure(operation, actual.error));
  return err(
    newFailure(operation, {
      kind: "residualsNotNormalized",
      expected: expected.value,
      actual: actual.value,
    }),
  );
}

function requireCanonical(value: JsonValue, operation: string): void {
  const bytes = canonicalBytes(value);
  if (!bytes.ok) throw new Abort(wrapFailure(operation, bytes.error));
}

function sourceToValue(source: SourceRefWire): JsonValue {
  return object([
    [IDENTITY, string(source.identity)],
    [REVISION, string(source.revision)],
  ]);
}

function digestsToValue(digests: ReadonlyMap<string, ProjectionDigestWire>): JsonValue {
  const fields: Field[] = [...digests].map(([name, digest]) => [name, digestToValue(digest)]);
  const sorted = sortedFields(fields, DIGESTS);
  return object(sorted.ok ? sorted.value : fields);
}

function digestToValue(digest: ProjectionDigestWire): JsonValue {
  const key = digest.scope.kind === "withinRuntime" ? WITHIN_RUNTIME : CROSS_LANGUAGE;
  return object([
    [DIGEST, string(digest.digest)],
    [SCOPE, object([[key, string(digest.scope.name)]])],
  ]);
}

function shapeFailure(value: JsonValue, field: string, expected: string): Abort {
  return new Abort(
    newFailure(FROM_VALUE, {
      kind: "unexpectedShape",
      field,
      expected,
      actual: value.kind,
    }),
  );
}

function rejectDuplicateKeys(fields: readonly Field[], path: string): void {
  for (const [index, [key]] of fields.entries()) {
    if (fields.slice(0, index).some(([earlier]) => earlier === key)) {
      throw new Abort(newFailure(FROM_VALUE, { kind: "duplicateKey", path, key }));
    }
  }
}

function fieldsOf(value: JsonValue, name: string): readonly Field[] {
  if (value.kind !== "object") throw shapeFailure(value, name, "object");
  return value.fields;
}

function ensureKeys(value: JsonValue, name: string, known: readonly string[]): void {
  const fields = fieldsOf(value, name);
  const unknown = fields.findIndex(([key]) => !known.includes(key));
  rejectDuplicateKeys(unknown < 0 ? fields : fields.slice(0, unknown), name);
  if (unknown >= 0) {
    throw new Abort(
      newFailure(FROM_VALUE, { kind: "unknownField", field: (fields[unknown] as Field)[0] }),
    );
  }
}

function field(object: JsonValue, name: string): JsonValue {
  if (object.kind === "object") {
    const found = object.fields.find(([key]) => key === name);
    if (found !== undefined) return found[1];
  }
  throw new Abort(newFailure(FROM_VALUE, { kind: "missingField", field: name }));
}

function stringField(object: JsonValue, name: string): string {
  const value = field(object, name);
  if (value.kind !== "string") throw shapeFailure(value, name, "string");
  return value.value;
}

function arrayField(object: JsonValue, name: string): readonly JsonValue[] {
  const value = field(object, name);
  if (value.kind !== "array") throw shapeFailure(value, name, "array");
  return value.items;
}

function sourceFromValue(value: JsonValue): SourceRefWire {
  ensureKeys(value, SOURCE, [IDENTITY, REVISION]);
  return { identity: stringField(value, IDENTITY), revision: stringField(value, REVISION) };
}

function scopeFromValue(value: JsonValue): DigestScope {
  ensureKeys(value, SCOPE, [WITHIN_RUNTIME, CROSS_LANGUAGE]);
  const fields = fieldsOf(value, SCOPE);
  const only = fields.length === 1 ? (fields[0] as Field) : null;
  if (only !== null && only[1].kind === "string") {
    if (only[0] === WITHIN_RUNTIME) return { kind: "withinRuntime", name: only[1].value };
    if (only[0] === CROSS_LANGUAGE) return { kind: "crossLanguage", name: only[1].value };
  }
  throw shapeFailure(value, SCOPE, "object with one of within_runtime or cross_language");
}

function digestFromValue(value: JsonValue): ProjectionDigestWire {
  ensureKeys(value, DIGEST, [DIGEST, SCOPE]);
  const digest = stringField(value, DIGEST);
  return { digest, scope: scopeFromValue(field(value, SCOPE)) };
}

function digestsFromValue(value: JsonValue): Map<string, ProjectionDigestWire> {
  const fields = fieldsOf(value, DIGESTS);
  rejectDuplicateKeys(fields, DIGESTS);
  const digests = new Map<string, ProjectionDigestWire>();
  for (const [name, digest] of fields) digests.set(name, digestFromValue(digest));
  return digests;
}

function fromValueOrAbort(value: JsonValue): CertificateWire {
  ensureKeys(value, "certificate", [
    RULE_REVISION,
    SOURCE,
    COORDINATE,
    DIGESTS,
    RESIDUALS,
    OBSERVATIONS,
    EVIDENCE,
  ]);
  const digests = digestsFromValue(field(value, DIGESTS));
  const residuals = arrayField(value, RESIDUALS).slice();
  const normalized = requireNormalizedResiduals(residuals, FROM_VALUE);
  if (!normalized.ok) throw new Abort(normalized.error);
  const coordinate = field(value, COORDINATE);
  const observations = field(value, OBSERVATIONS);
  const evidence = field(value, EVIDENCE);
  requireCanonical(coordinate, FROM_VALUE);
  requireCanonical(observations, FROM_VALUE);
  requireCanonical(evidence, FROM_VALUE);
  return new CertificateWire({
    ruleRevision: stringField(value, RULE_REVISION),
    source: sourceFromValue(field(value, SOURCE)),
    coordinate,
    digests,
    residuals,
    observations,
    evidence,
  });
}
