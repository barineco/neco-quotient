import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { canonicalBytes } from "../src/index.ts";
import { arr, indexOfText, obj, text, unwrap } from "./support.ts";


describe("permutation", () => {
  it("object_key_insertion_order_does_not_change_canonical_bytes", () => {
    const forward = obj(["a", text("1")], ["b", text("2")], ["c", arr(text("x"), text("y"))]);
    const reversed = obj(["c", arr(text("x"), text("y"))], ["b", text("2")], ["a", text("1")]);
    assert.deepEqual(unwrap(canonicalBytes(forward)), unwrap(canonicalBytes(reversed)));
  });

  it("nested_object_key_insertion_order_does_not_change_canonical_bytes", () => {
    const forward = obj([
      "outer",
      obj(["p", text("1")], ["q", obj(["m", text("3")], ["n", text("4")])]),
    ]);
    const reversed = obj([
      "outer",
      obj(["q", obj(["n", text("4")], ["m", text("3")])], ["p", text("1")]),
    ]);
    const changed = obj([
      "outer",
      obj(["p", text("1")], ["q", obj(["m", text("3")], ["n", text("5")])]),
    ]);
    const encoded = unwrap(canonicalBytes(forward));
    assert.deepEqual(encoded, unwrap(canonicalBytes(reversed)));
    assert.notDeepEqual(encoded, unwrap(canonicalBytes(changed)));
  });

  it("non_ascii_keys_are_ordered_by_utf8_bytes", () => {
    const forward = obj(
      ["あ", text("1")],
      ["a", text("2")],
      ["é", text("3")],
      ["Z", text("4")],
      ["\u{1f600}", text("5")],
      ["｡", text("6")],
    );
    const reversed = obj(
      ["｡", text("6")],
      ["Z", text("4")],
      ["é", text("3")],
      ["\u{1f600}", text("5")],
      ["a", text("2")],
      ["あ", text("1")],
    );
    const encoded = unwrap(canonicalBytes(forward));
    assert.deepEqual(encoded, unwrap(canonicalBytes(reversed)));

    const positions = ['"Z":', '"a":', '"é":', '"あ":', '"｡":', '"\u{1f600}":']
      .map((needle) => indexOfText(encoded, needle))
      .filter((position) => position >= 0);
    assert.equal(positions.length, 6);
    assert.ok(positions.every((position, index) => index === 0 || (positions[index - 1] as number) < position));

    const halfwidth = indexOfText(encoded, '"｡":');
    const emoji = indexOfText(encoded, '"\u{1f600}":');
    assert.ok(halfwidth < emoji);
  });

  it("digest_name_insertion_order_does_not_change_canonical_bytes", () => {
    const entry = (fill: string) =>
      obj(["digest", text(fill)], ["scope", obj(["cross_language", text("sha256")])]);
    const forward = obj(["～", entry("1")], ["\u{1f600}", entry("2")], ["evidence", entry("3")]);
    const reversed = obj(["evidence", entry("3")], ["\u{1f600}", entry("2")], ["～", entry("1")]);
    const encoded = unwrap(canonicalBytes(forward));
    assert.deepEqual(encoded, unwrap(canonicalBytes(reversed)));
    const fullwidthTilde = indexOfText(encoded, '"～":');
    const emoji = indexOfText(encoded, '"\u{1f600}":');
    assert.ok(fullwidthTilde < emoji);
  });

  it("u_ff5e_sorts_before_u_10000_although_utf16_orders_them_the_other_way", () => {
    const encoded = unwrap(canonicalBytes(obj(["\u{10000}", text("v")], ["～", text("v")])));
    assert.ok(indexOfText(encoded, '"～":') < indexOfText(encoded, '"\u{10000}":'));
  });
});
