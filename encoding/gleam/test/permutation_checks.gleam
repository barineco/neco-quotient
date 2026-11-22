import check.{type Outcome, all, expect, expect_eq, lift, text}
import gleam/bit_array
import gleam/list
import gleam/result
import neco_quotient_encoding/canonical.{canonical_bytes}
import neco_quotient_encoding/json.{type JsonValue, JsonArray, JsonObject}

pub fn tests() -> List(#(String, fn() -> Outcome)) {
  [
    #(
      "object_key_insertion_order_does_not_change_canonical_bytes",
      object_key_insertion_order_does_not_change_canonical_bytes,
    ),
    #(
      "nested_object_key_insertion_order_does_not_change_canonical_bytes",
      nested_object_key_insertion_order_does_not_change_canonical_bytes,
    ),
    #(
      "non_ascii_keys_are_ordered_by_utf8_bytes",
      non_ascii_keys_are_ordered_by_utf8_bytes,
    ),
    #(
      "digest_name_insertion_order_does_not_change_canonical_bytes",
      digest_name_insertion_order_does_not_change_canonical_bytes,
    ),
  ]
}

fn object_key_insertion_order_does_not_change_canonical_bytes() -> Outcome {
  let forward =
    JsonObject([
      #("a", text("1")),
      #("b", text("2")),
      #("c", JsonArray([text("x"), text("y")])),
    ])
  let reversed =
    JsonObject([
      #("c", JsonArray([text("x"), text("y")])),
      #("b", text("2")),
      #("a", text("1")),
    ])
  use first <- result.try(lift(canonical_bytes(forward)))
  use second <- result.try(lift(canonical_bytes(reversed)))
  expect_eq(first, second, "bytes")
}

fn nested_object_key_insertion_order_does_not_change_canonical_bytes() -> Outcome {
  let forward =
    JsonObject([
      #(
        "outer",
        JsonObject([
          #("p", text("1")),
          #("q", JsonObject([#("m", text("3")), #("n", text("4"))])),
        ]),
      ),
    ])
  let reversed =
    JsonObject([
      #(
        "outer",
        JsonObject([
          #("q", JsonObject([#("n", text("4")), #("m", text("3"))])),
          #("p", text("1")),
        ]),
      ),
    ])
  let changed =
    JsonObject([
      #(
        "outer",
        JsonObject([
          #("p", text("1")),
          #("q", JsonObject([#("m", text("3")), #("n", text("5"))])),
        ]),
      ),
    ])
  use encoded <- result.try(lift(canonical_bytes(forward)))
  use from_reversed <- result.try(lift(canonical_bytes(reversed)))
  use from_changed <- result.try(lift(canonical_bytes(changed)))
  all([
    expect_eq(encoded, from_reversed, "reversed"),
    expect(encoded != from_changed, "changed value differs"),
  ])
}

pub fn position_of(haystack: BitArray, needle: String) -> Result(Int, Nil) {
  let needle_bytes = bit_array.from_string(needle)
  let width = bit_array.byte_size(needle_bytes)
  find_from(haystack, needle_bytes, width, 0, bit_array.byte_size(haystack))
}

fn find_from(
  haystack: BitArray,
  needle: BitArray,
  width: Int,
  offset: Int,
  size: Int,
) -> Result(Int, Nil) {
  case offset + width > size {
    True -> Error(Nil)
    False ->
      case bit_array.slice(haystack, offset, width) {
        Ok(window) if window == needle -> Ok(offset)
        _ -> find_from(haystack, needle, width, offset + 1, size)
      }
  }
}

fn increasing(positions: List(Int)) -> Bool {
  case positions {
    [first, second, ..rest] -> first < second && increasing([second, ..rest])
    _ -> True
  }
}

fn non_ascii_keys_are_ordered_by_utf8_bytes() -> Outcome {
  let forward =
    JsonObject([
      #("\u{3042}", text("1")),
      #("a", text("2")),
      #("\u{e9}", text("3")),
      #("Z", text("4")),
      #("\u{1f600}", text("5")),
      #("\u{ff61}", text("6")),
    ])
  let reversed =
    JsonObject([
      #("\u{ff61}", text("6")),
      #("Z", text("4")),
      #("\u{e9}", text("3")),
      #("\u{1f600}", text("5")),
      #("a", text("2")),
      #("\u{3042}", text("1")),
    ])
  use encoded <- result.try(lift(canonical_bytes(forward)))
  use from_reversed <- result.try(lift(canonical_bytes(reversed)))
  let needles = [
    "\"Z\":",
    "\"a\":",
    "\"\u{e9}\":",
    "\"\u{3042}\":",
    "\"\u{ff61}\":",
    "\"\u{1f600}\":",
  ]
  let positions =
    needles
    |> list.filter_map(fn(needle) { position_of(encoded, needle) })
  all([
    expect_eq(encoded, from_reversed, "reversed"),
    expect_eq(list.length(positions), 6, "all keys found"),
    expect(increasing(positions), "keys follow the UTF-8 byte order"),
    expect(
      precedes(encoded, "\"\u{ff61}\":", "\"\u{1f600}\":"),
      "U+FF61 precedes U+1F600",
    ),
  ])
}

fn entry(fill: String) -> JsonValue {
  JsonObject([
    #("digest", text(fill)),
    #("scope", JsonObject([#("cross_language", text("sha256"))])),
  ])
}

fn digest_name_insertion_order_does_not_change_canonical_bytes() -> Outcome {
  let forward =
    JsonObject([
      #("\u{ff5e}", entry("1")),
      #("\u{1f600}", entry("2")),
      #("evidence", entry("3")),
    ])
  let reversed =
    JsonObject([
      #("evidence", entry("3")),
      #("\u{1f600}", entry("2")),
      #("\u{ff5e}", entry("1")),
    ])
  use encoded <- result.try(lift(canonical_bytes(forward)))
  use from_reversed <- result.try(lift(canonical_bytes(reversed)))
  all([
    expect_eq(encoded, from_reversed, "reversed"),
    expect(
      precedes(encoded, "\"\u{ff5e}\":", "\"\u{1f600}\":"),
      "U+FF5E precedes U+1F600",
    ),
  ])
}

fn precedes(encoded: BitArray, first: String, second: String) -> Bool {
  case position_of(encoded, first), position_of(encoded, second) {
    Ok(left), Ok(right) -> left < right
    _, _ -> False
  }
}
