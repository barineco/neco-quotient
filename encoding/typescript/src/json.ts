export type JsonValue =
  | { readonly kind: "null" }
  | { readonly kind: "bool"; readonly value: boolean }
  | { readonly kind: "string"; readonly value: string }
  | { readonly kind: "number"; readonly notation: string }
  | { readonly kind: "array"; readonly items: readonly JsonValue[] }
  | {
      readonly kind: "object";
      readonly fields: readonly (readonly [string, JsonValue])[];
    };
