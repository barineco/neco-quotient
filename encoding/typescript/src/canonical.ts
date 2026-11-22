import type { EncodingCondition, EncodingFailure } from "./failure.ts";
import { newFailure, wrapFailure } from "./failure.ts";
import type { JsonValue } from "./json.ts";
import { parseJson } from "./parser.ts";
import { err, ok, type Result } from "./result.ts";

type Field = readonly [string, JsonValue];

const encoder = new TextEncoder();

export function compareBytes(left: Uint8Array, right: Uint8Array): number {
  const shared = Math.min(left.length, right.length);
  for (let index = 0; index < shared; index += 1) {
    const l = left[index] as number;
    const r = right[index] as number;
    if (l !== r) return l < r ? -1 : 1;
  }
  return left.length - right.length;
}

export function equalBytes(left: Uint8Array, right: Uint8Array): boolean {
  return left.length === right.length && compareBytes(left, right) === 0;
}

export function isWellFormedValue(value: JsonValue): boolean {
  switch (value.kind) {
    case "null":
    case "bool":
    case "number":
      return true;
    case "string":
      return value.value.isWellFormed();
    case "array":
      return value.items.every(isWellFormedValue);
    case "object":
      return value.fields.every(([key, child]) => key.isWellFormed() && isWellFormedValue(child));
  }
}

export function surrogateCondition(): EncodingCondition {
  return { kind: "parse", message: "a string contains an unpaired surrogate" };
}

export function canonicalBytes(value: JsonValue): Result<Uint8Array, EncodingFailure> {
  if (!isWellFormedValue(value)) {
    return err(newFailure("canonical_bytes", surrogateCondition()));
  }
  const parts: string[] = [];
  const condition = writeCanonical(value, "$", parts);
  if (condition !== null) return err(newFailure("canonical_bytes", condition));
  return ok(encoder.encode(parts.join("")));
}

export function decodeCanonical(bytes: Uint8Array): Result<JsonValue, EncodingFailure> {
  const parsed = parseJson(bytes);
  if (!parsed.ok) {
    return err(newFailure("decode_canonical", { kind: "parse", message: parsed.error }));
  }
  const expected = canonicalBytes(parsed.value);
  if (!expected.ok) return err(wrapFailure("decode_canonical", expected.error));
  if (!equalBytes(expected.value, bytes)) {
    return err(
      newFailure("decode_canonical", {
        kind: "notCanonical",
        expected: expected.value,
        actual: bytes.slice(),
      }),
    );
  }
  return ok(parsed.value);
}

export function normalizeValue(value: JsonValue): Result<JsonValue, EncodingCondition> {
  return normalizeAt(value, "$");
}

function normalizeAt(value: JsonValue, path: string): Result<JsonValue, EncodingCondition> {
  switch (value.kind) {
    case "null":
    case "bool":
    case "string":
      return ok(value);
    case "number":
      return err({ kind: "numberNotCanonical", path });
    case "array": {
      const items: JsonValue[] = [];
      for (const [index, item] of value.items.entries()) {
        const normalized = normalizeAt(item, `${path}[${index}]`);
        if (!normalized.ok) return normalized;
        items.push(normalized.value);
      }
      return ok({ kind: "array", items });
    }
    case "object": {
      const sorted = sortedFields(value.fields, path);
      if (!sorted.ok) return sorted;
      const fields: Field[] = [];
      for (const [key, child] of sorted.value) {
        const normalized = normalizeAt(child, `${path}.${key}`);
        if (!normalized.ok) return normalized;
        fields.push([key, normalized.value]);
      }
      return ok({ kind: "object", fields });
    }
  }
}

function writeCanonical(value: JsonValue, path: string, parts: string[]): EncodingCondition | null {
  switch (value.kind) {
    case "null":
      parts.push("null");
      return null;
    case "bool":
      parts.push(value.value ? "true" : "false");
      return null;
    case "number":
      return { kind: "numberNotCanonical", path };
    case "string":
      parts.push(quote(value.value));
      return null;
    case "array": {
      parts.push("[");
      for (const [index, item] of value.items.entries()) {
        if (index > 0) parts.push(",");
        const condition = writeCanonical(item, `${path}[${index}]`, parts);
        if (condition !== null) return condition;
      }
      parts.push("]");
      return null;
    }
    case "object": {
      const sorted = sortedFields(value.fields, path);
      if (!sorted.ok) return sorted.error;
      parts.push("{");
      for (const [index, [key, child]] of sorted.value.entries()) {
        if (index > 0) parts.push(",");
        parts.push(quote(key), ":");
        const condition = writeCanonical(child, `${path}.${key}`, parts);
        if (condition !== null) return condition;
      }
      parts.push("}");
      return null;
    }
  }
}

export function sortedFields(
  fields: readonly Field[],
  path: string,
): Result<readonly Field[], EncodingCondition> {
  const keyed = fields.map((field) => ({ field, bytes: encoder.encode(field[0]) }));
  keyed.sort((left, right) => compareBytes(left.bytes, right.bytes));
  for (let index = 1; index < keyed.length; index += 1) {
    const previous = keyed[index - 1] as (typeof keyed)[number];
    const current = keyed[index] as (typeof keyed)[number];
    if (previous.field[0] === current.field[0]) {
      return err({ kind: "duplicateKey", path, key: previous.field[0] });
    }
  }
  return ok(keyed.map((entry) => entry.field));
}

function quote(text: string): string {
  let out = '"';
  for (let index = 0; index < text.length; index += 1) {
    const unit = text.charCodeAt(index);
    switch (unit) {
      case 0x22:
        out += '\\"';
        break;
      case 0x5c:
        out += "\\\\";
        break;
      case 0x08:
        out += "\\b";
        break;
      case 0x0c:
        out += "\\f";
        break;
      case 0x0a:
        out += "\\n";
        break;
      case 0x0d:
        out += "\\r";
        break;
      case 0x09:
        out += "\\t";
        break;
      default:
        out += unit < 0x20 ? `\\u${unit.toString(16).padStart(4, "0")}` : text.charAt(index);
    }
  }
  return `${out}"`;
}
