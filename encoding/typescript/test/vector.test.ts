import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { canonicalBytes, sha256Hex } from "../src/index.ts";
import { text, unwrap, utf8 } from "./support.ts";

describe("vector", () => {
  it("escape_table_matches_canonical_output", () => {
    const table: [string, string][] = [
      ['"', '\\"'],
      ["\\", "\\\\"],
      ["\u0008", "\\b"],
      ["\u000c", "\\f"],
      ["\n", "\\n"],
      ["\r", "\\r"],
      ["\t", "\\t"],
      ["\u0000", "\\u0000"],
      ["\u001f", "\\u001f"],
      ["/", "/"],
      ["\u007f", "\u007f"],
      ["é", "é"],
      ["日", "日"],
      ["\u{1f600}", "\u{1f600}"],
    ];
    for (const [input, output] of table) {
      assert.deepEqual(unwrap(canonicalBytes(text(input))), utf8(`"${output}"`), `input ${JSON.stringify(input)}`);
    }
  });

  it("control_character_is_written_as_lowercase_unicode_escape", () => {
    assert.deepEqual(unwrap(canonicalBytes(text("a\u001fb"))), utf8('"a\\u001fb"'));
  });

  it("sha256_matches_fips_180_4_vectors", () => {
    assert.equal(
      unwrap(sha256Hex(utf8(""))),
      "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
    );
    assert.equal(
      unwrap(sha256Hex(utf8("abc"))),
      "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
    );
    assert.equal(
      unwrap(sha256Hex(utf8("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"))),
      "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
    );
  });
});
