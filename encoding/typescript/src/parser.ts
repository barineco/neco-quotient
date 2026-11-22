import type { JsonValue } from "./json.ts";
import { err, ok, type Result } from "./result.ts";

const MAX_DEPTH = 128;

class ParseFailure extends Error {}

type State = { readonly text: string; position: number; depth: number };

export function parseJson(bytes: Uint8Array): Result<JsonValue, string> {
  let text: string;
  try {
    text = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(bytes);
  } catch {
    return err("the input is not valid UTF-8");
  }
  const state: State = { text, position: 0, depth: 0 };
  try {
    const value = parseValue(state);
    skipWhitespace(state);
    if (state.position < text.length) fail(state, "trailing content");
    return ok(value);
  } catch (error) {
    if (error instanceof ParseFailure) return err(error.message);
    throw error;
  }
}

function fail(state: State, message: string): never {
  throw new ParseFailure(`${message} at ${state.position}`);
}

function skipWhitespace(state: State): void {
  for (;;) {
    const character = state.text[state.position];
    if (character === " " || character === "\t" || character === "\n" || character === "\r") {
      state.position += 1;
    } else {
      return;
    }
  }
}

function expect(state: State, expected: string): void {
  const character = state.text[state.position];
  if (character === undefined) fail(state, "unexpected end");
  if (character !== expected) fail(state, "unexpected character");
  state.position += 1;
}

function literal(state: State, word: string): void {
  for (const character of word) expect(state, character);
}

function isDigit(character: string | undefined): boolean {
  return character !== undefined && character >= "0" && character <= "9";
}

function parseValue(state: State): JsonValue {
  skipWhitespace(state);
  const character = state.text[state.position];
  switch (character) {
    case undefined:
      return fail(state, "unexpected end");
    case "n":
      literal(state, "null");
      return { kind: "null" };
    case "t":
      literal(state, "true");
      return { kind: "bool", value: true };
    case "f":
      literal(state, "false");
      return { kind: "bool", value: false };
    case '"':
      return { kind: "string", value: parseString(state) };
    case "[":
      return parseArray(state);
    case "{":
      return parseObject(state);
    default:
      if (character === "-" || isDigit(character)) return parseNumber(state);
      return fail(state, "unexpected character");
  }
}

function parseNumber(state: State): JsonValue {
  const start = state.position;
  if (state.text[state.position] === "-") state.position += 1;
  const first = state.text[state.position];
  if (first === "0") {
    state.position += 1;
  } else if (first !== undefined && first >= "1" && first <= "9") {
    state.position += 1;
    while (isDigit(state.text[state.position])) state.position += 1;
  } else {
    fail(state, "invalid number");
  }
  if (state.text[state.position] === ".") {
    state.position += 1;
    const digits = state.position;
    while (isDigit(state.text[state.position])) state.position += 1;
    if (state.position === digits) fail(state, "invalid number");
  }
  const exponent = state.text[state.position];
  if (exponent === "e" || exponent === "E") {
    state.position += 1;
    const sign = state.text[state.position];
    if (sign === "+" || sign === "-") state.position += 1;
    const digits = state.position;
    while (isDigit(state.text[state.position])) state.position += 1;
    if (state.position === digits) fail(state, "invalid number");
  }
  return { kind: "number", notation: state.text.slice(start, state.position) };
}

function hex4(state: State): number {
  let value = 0;
  for (let count = 0; count < 4; count += 1) {
    const character = state.text[state.position];
    if (character === undefined) fail(state, "invalid unicode escape");
    state.position += 1;
    const code = character.charCodeAt(0);
    let digit = -1;
    if (code >= 0x30 && code <= 0x39) digit = code - 0x30;
    else if (code >= 0x61 && code <= 0x66) digit = code - 0x61 + 10;
    else if (code >= 0x41 && code <= 0x46) digit = code - 0x41 + 10;
    if (digit < 0) fail(state, "invalid unicode escape");
    value = value * 16 + digit;
  }
  return value;
}

function parseEscape(state: State): string {
  const character = state.text[state.position];
  if (character === undefined) return fail(state, "unexpected end");
  state.position += 1;
  switch (character) {
    case '"':
      return '"';
    case "\\":
      return "\\";
    case "/":
      return "/";
    case "b":
      return "\b";
    case "f":
      return "\f";
    case "n":
      return "\n";
    case "r":
      return "\r";
    case "t":
      return "\t";
    case "u": {
      const high = hex4(state);
      if (high >= 0xd800 && high <= 0xdbff) {
        if (state.text[state.position] !== "\\" || state.text[state.position + 1] !== "u") {
          fail(state, "invalid unicode escape");
        }
        state.position += 2;
        const low = hex4(state);
        if (low < 0xdc00 || low > 0xdfff) fail(state, "invalid unicode escape");
        return String.fromCharCode(high, low);
      }
      if (high >= 0xdc00 && high <= 0xdfff) fail(state, "invalid unicode escape");
      return String.fromCharCode(high);
    }
    default:
      return fail(state, "invalid escape");
  }
}

function parseString(state: State): string {
  expect(state, '"');
  let out = "";
  for (;;) {
    const character = state.text[state.position];
    if (character === undefined) fail(state, "unexpected end");
    state.position += 1;
    if (character === '"') return out;
    if (character === "\\") {
      out += parseEscape(state);
    } else if (character.charCodeAt(0) < 0x20) {
      state.position -= 1;
      fail(state, "unexpected character");
    } else {
      out += character;
    }
  }
}

function enter(state: State): void {
  state.depth += 1;
  if (state.depth > MAX_DEPTH) fail(state, "nesting too deep");
}

function parseArray(state: State): JsonValue {
  expect(state, "[");
  enter(state);
  skipWhitespace(state);
  const items: JsonValue[] = [];
  if (state.text[state.position] === "]") {
    state.position += 1;
    state.depth -= 1;
    return { kind: "array", items };
  }
  for (;;) {
    items.push(parseValue(state));
    skipWhitespace(state);
    const character = state.text[state.position];
    if (character === ",") {
      state.position += 1;
    } else if (character === "]") {
      state.position += 1;
      state.depth -= 1;
      return { kind: "array", items };
    } else if (character === undefined) {
      fail(state, "unexpected end");
    } else {
      fail(state, "unexpected character");
    }
  }
}

function parseObject(state: State): JsonValue {
  expect(state, "{");
  enter(state);
  skipWhitespace(state);
  const fields: (readonly [string, JsonValue])[] = [];
  if (state.text[state.position] === "}") {
    state.position += 1;
    state.depth -= 1;
    return { kind: "object", fields };
  }
  for (;;) {
    skipWhitespace(state);
    const opening = state.text[state.position];
    if (opening === undefined) fail(state, "unexpected end");
    if (opening !== '"') fail(state, "unexpected character");
    const key = parseString(state);
    skipWhitespace(state);
    expect(state, ":");
    fields.push([key, parseValue(state)]);
    skipWhitespace(state);
    const character = state.text[state.position];
    if (character === ",") {
      state.position += 1;
    } else if (character === "}") {
      state.position += 1;
      state.depth -= 1;
      return { kind: "object", fields };
    } else if (character === undefined) {
      fail(state, "unexpected end");
    } else {
      fail(state, "unexpected character");
    }
  }
}
