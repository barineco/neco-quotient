import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { describe, it } from "node:test";
import { apply, keyedBlocksOf } from "../src/index.ts";

const CASES_URL = new URL("../../../comparison/quotient-application/cases.json", import.meta.url);
const OUTCOMES_URL = new URL(
  "../../../comparison/quotient-application/lean-outcomes.json",
  import.meta.url,
);

type CaseRow = {
  readonly name: string;
  readonly entries: readonly { readonly key: string; readonly value: string }[];
  readonly lookup: string;
};

type Json = null | boolean | string | readonly Json[] | { readonly [key: string]: Json };
type OutcomeRow = {
  readonly name: string;
  readonly construction: Json;
  readonly application: Json;
};

function outcomeOf(row: CaseRow): OutcomeRow {
  const built = keyedBlocksOf(row.entries.map((entry) => [entry.key, entry.value] as const));
  if (built.kind === "duplicate") {
    return {
      name: row.name,
      construction: { kind: "duplicate", key: built.key },
      application: null,
    };
  }
  const applied = apply(built.blocks, row.lookup);
  return {
    name: row.name,
    construction: {
      kind: "ok",
      entries: built.blocks.entries().map(([key, value]) => ({ key, value })),
    },
    application:
      applied.kind === "value"
        ? { kind: "value", value: applied.value }
        : { kind: "residual", key: applied.key },
  };
}

function compactJson(value: Json): string {
  if (value === null || typeof value === "boolean") return String(value);
  if (typeof value === "string") return JSON.stringify(value);
  if (Array.isArray(value)) return "[" + value.map((item) => compactJson(item as Json)).join(",") + "]";
  const object = value as { readonly [key: string]: Json };
  const keys = Object.keys(object).sort((left, right) =>
    Buffer.compare(Buffer.from(left, "utf8"), Buffer.from(right, "utf8")),
  );
  const fields = keys.map((key) => JSON.stringify(key) + ":" + compactJson(object[key] as Json));
  return "{" + fields.join(",") + "}";
}

const casesText = readFileSync(CASES_URL, "utf8");
const outcomesText = readFileSync(OUTCOMES_URL, "utf8");
const cases = JSON.parse(casesText) as CaseRow[];
const lean = JSON.parse(outcomesText) as OutcomeRow[];

describe("quotient application comparison", () => {
  it("reads the input files in canonical form", () => {
    assert.equal(compactJson(cases as unknown as Json), casesText);
    assert.equal(compactJson(lean as unknown as Json), outcomesText);
  });

  it("matches the Lean outcomes", () => {
    assert.equal(cases.length, lean.length);
    const differences = cases.filter((row, index) => {
      const expected = lean[index] as OutcomeRow;
      return compactJson(outcomeOf(row) as unknown as Json) !== compactJson(expected as unknown as Json);
    });
    console.error("quotient-application compared=" + cases.length + " diff=" + differences.length);
    assert.deepEqual(
      differences.map((row) => row.name),
      [],
    );
  });

  it("has unique names and every outcome kind", () => {
    const names = cases.map((row) => row.name);
    assert.equal(new Set(names).size, names.length);
    assert.deepEqual(names, lean.map((row) => row.name));
    const kinds = new Set(
      lean.map((row) => {
        const construction = (row.construction as { kind: string }).kind;
        const application = row.application as { kind: string } | null;
        return application === null ? construction : construction + "/" + application.kind;
      }),
    );
    assert.deepEqual(kinds, new Set(["duplicate", "ok/value", "ok/residual"]));
  });
});
