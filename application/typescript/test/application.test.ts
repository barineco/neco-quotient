import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { apply, keyedBlocksOf } from "../src/index.ts";

function built(entries: readonly (readonly [string, number])[]) {
  const result = keyedBlocksOf(entries);
  if (result.kind !== "built") throw new Error("expected a built table");
  return result.blocks;
}

describe("quotient application", () => {
  it("returns the value of a present key", () => {
    const blocks = built([["a", 0], ["b", 1], ["c", 2]]);
    assert.deepEqual(apply(blocks, "b"), { kind: "value", value: 1 });
  });

  it("returns a residual carrying the absent key", () => {
    assert.deepEqual(apply(built([["a", 0]]), "z"), { kind: "residual", key: "z" });
  });

  it("returns entries in construction order", () => {
    const blocks = built([["c", 0], ["a", 1], ["b", 2]]);
    assert.deepEqual(blocks.entries(), [["c", 0], ["a", 1], ["b", 2]]);
  });

  it("reports the first duplicate in scan order", () => {
    assert.deepEqual(keyedBlocksOf([["a", 0], ["b", 1], ["b", 2], ["a", 3]]), {
      kind: "duplicate",
      key: "b",
    });
  });

  it("returns a residual for the empty table", () => {
    assert.deepEqual(apply(built([]), ""), { kind: "residual", key: "" });
  });
});
