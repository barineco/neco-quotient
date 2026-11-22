export type EncodingCondition =
  | { readonly kind: "numberNotCanonical"; readonly path: string }
  | { readonly kind: "duplicateKey"; readonly path: string; readonly key: string }
  | {
      readonly kind: "notCanonical";
      readonly expected: Uint8Array;
      readonly actual: Uint8Array;
    }
  | { readonly kind: "parse"; readonly message: string }
  | { readonly kind: "missingField"; readonly field: string }
  | { readonly kind: "unknownField"; readonly field: string }
  | {
      readonly kind: "unexpectedShape";
      readonly field: string;
      readonly expected: string;
      readonly actual: string;
    }
  | {
      readonly kind: "residualsNotNormalized";
      readonly expected: Uint8Array;
      readonly actual: Uint8Array;
    }
  | { readonly kind: "messageTooLong"; readonly length: number; readonly maximum: bigint };

export type EncodingFailure = {
  readonly operation: string;
  readonly condition: EncodingCondition;
  readonly contributing: readonly EncodingFailure[];
};

export function newFailure(operation: string, condition: EncodingCondition): EncodingFailure {
  return { operation, condition, contributing: [] };
}

export function wrapFailure(operation: string, inner: EncodingFailure): EncodingFailure {
  return { operation, condition: inner.condition, contributing: [inner] };
}

export function conditionName(failure: EncodingFailure): string {
  switch (failure.condition.kind) {
    case "numberNotCanonical":
      return "number_not_canonical";
    case "duplicateKey":
      return "duplicate_key";
    case "notCanonical":
      return "not_canonical";
    case "parse":
      return "parse_failed";
    case "missingField":
      return "missing_field";
    case "unknownField":
      return "unknown_field";
    case "unexpectedShape":
      return "unexpected_shape";
    case "residualsNotNormalized":
      return "residuals_not_normalized";
    case "messageTooLong":
      return "message_too_long";
  }
}
