import check.{type Outcome, all, expect_eq, lift, text, utf8}
import gleam/bit_array
import gleam/list
import gleam/result
import neco_quotient_encoding/canonical.{
  canonical_bytes, decode_canonical, normalize_residuals,
}
import neco_quotient_encoding/certificate.{
  CertificateWire, ProjectionDigestWire, WithinRuntime,
}
import neco_quotient_encoding/digest.{sha256_hex}
import neco_quotient_encoding/json.{
  JsonArray, JsonNumber, JsonObject, JsonString,
}

import gleam/dict

pub fn tests() -> List(#(String, fn() -> Outcome)) {
  [
    #(
      "escape_table_matches_canonical_output",
      escape_table_matches_canonical_output,
    ),
    #(
      "control_character_is_written_as_lowercase_unicode_escape",
      control_character_is_written_as_lowercase_unicode_escape,
    ),
    #("sha256_matches_fips_180_4_vectors", sha256_matches_fips_180_4_vectors),
    #("normalize_residuals_is_idempotent", normalize_residuals_is_idempotent),
    #(
      "normalize_residuals_is_order_independent",
      normalize_residuals_is_order_independent,
    ),
    #(
      "normalize_residuals_removes_duplicates",
      normalize_residuals_removes_duplicates,
    ),
    #(
      "scope_difference_for_same_name_changes_wire_bytes",
      scope_difference_for_same_name_changes_wire_bytes,
    ),
    #("decode_rejects_unpaired_surrogates", decode_rejects_unpaired_surrogates),
    #("decode_depth_limit_matches_the_reference_parser", decode_depth_limit),
    #(
      "sorting_and_duplicates_scale_to_many_elements",
      sorting_and_duplicates_scale_to_many_elements,
    ),
  ]
}

fn escape_table_matches_canonical_output() -> Outcome {
  let table = [
    #("\"", "\\\""),
    #("\\", "\\\\"),
    #("\u{8}", "\\b"),
    #("\u{c}", "\\f"),
    #("\n", "\\n"),
    #("\r", "\\r"),
    #("\t", "\\t"),
    #("\u{0}", "\\u0000"),
    #("\u{1f}", "\\u001f"),
    #("/", "/"),
    #("\u{7f}", "\u{7f}"),
    #("\u{e9}", "\u{e9}"),
    #("\u{65e5}", "\u{65e5}"),
    #("\u{1f600}", "\u{1f600}"),
  ]
  list.map(table, fn(pair) {
    let expected = utf8("\"" <> pair.1 <> "\"")
    use actual <- result.try(lift(canonical_bytes(JsonString(pair.0))))
    expect_eq(actual, expected, "input " <> pair.0)
  })
  |> all
}

fn control_character_is_written_as_lowercase_unicode_escape() -> Outcome {
  use actual <- result.try(lift(canonical_bytes(JsonString("a\u{1f}b"))))
  expect_eq(actual, utf8("\"a\\u001fb\""), "escape")
}

fn sha256_matches_fips_180_4_vectors() -> Outcome {
  use empty <- result.try(lift(sha256_hex(<<>>)))
  use abc <- result.try(lift(sha256_hex(utf8("abc"))))
  use long <- result.try(
    lift(
      sha256_hex(utf8(
        "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
      )),
    ),
  )
  all([
    expect_eq(
      empty,
      "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
      "empty",
    ),
    expect_eq(
      abc,
      "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
      "abc",
    ),
    expect_eq(
      long,
      "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
      "448 bits",
    ),
  ])
}

fn normalize_residuals_is_idempotent() -> Outcome {
  let input = [
    JsonObject([#("y", text("2")), #("x", text("1"))]),
    JsonArray([text("z")]),
    JsonObject([#("x", text("1")), #("y", text("2"))]),
  ]
  use once <- result.try(lift(normalize_residuals(input)))
  use twice <- result.try(lift(normalize_residuals(once)))
  expect_eq(twice, once, "second pass")
}

fn normalize_residuals_is_order_independent() -> Outcome {
  let first = JsonObject([#("x", text("1")), #("y", text("2"))])
  let first_permuted = JsonObject([#("y", text("2")), #("x", text("1"))])
  let second = JsonObject([#("k", text("v"))])
  use one <- result.try(
    lift(normalize_residuals([first, second, first_permuted])),
  )
  use two <- result.try(
    lift(normalize_residuals([second, first_permuted, first])),
  )
  expect_eq(one, two, "normalized lists")
}

fn normalize_residuals_removes_duplicates() -> Outcome {
  let first = JsonObject([#("x", text("1")), #("y", text("2"))])
  let first_permuted = JsonObject([#("y", text("2")), #("x", text("1"))])
  let second = JsonArray([text("z")])
  use normalized <- result.try(
    lift(normalize_residuals([first, second, first_permuted])),
  )
  expect_eq(list.length(normalized), 2, "length")
}

fn scope_difference_for_same_name_changes_wire_bytes() -> Outcome {
  let base = CertificateWire(..check.certificate([]), digests: dict.new())
  let within =
    ProjectionDigestWire(
      digest: repeat("a", 64, ""),
      scope: WithinRuntime("rust"),
    )
  let cross =
    ProjectionDigestWire(
      digest: repeat("a", 64, ""),
      scope: certificate.CrossLanguage("scheme-1"),
    )
  use one <- result.try(
    lift(certificate.canonical_bytes(
      CertificateWire(..base, digests: dict.from_list([#("p1", within)])),
    )),
  )
  use two <- result.try(
    lift(certificate.canonical_bytes(
      CertificateWire(..base, digests: dict.from_list([#("p1", cross)])),
    )),
  )
  check.expect(one != two, "the scope changes the bytes")
}

fn repeat(piece: String, count: Int, acc: String) -> String {
  case count {
    0 -> acc
    _ -> repeat(piece, count - 1, acc <> piece)
  }
}

fn decode_rejects_unpaired_surrogates() -> Outcome {
  all([
    expect_eq(
      check.condition_of(decode_canonical(utf8("\"\\ud800\""))),
      "parse_failed",
      "high",
    ),
    expect_eq(
      check.condition_of(decode_canonical(utf8("\"\\udc00\""))),
      "parse_failed",
      "low",
    ),
    expect_eq(
      check.condition_of(decode_canonical(utf8("\"\\ud83d\\ude00\""))),
      "not_canonical",
      "pair",
    ),
    expect_eq(
      check.condition_of(decode_canonical(<<34, 255, 34>>)),
      "parse_failed",
      "invalid UTF-8",
    ),
    expect_eq(
      check.condition_of(decode_canonical(<<34, 0xED, 0xA0, 0x80, 34>>)),
      "parse_failed",
      "UTF-8 encoded surrogate",
    ),
  ])
}

fn sorting_and_duplicates_scale_to_many_elements() -> Outcome {
  let count = 3000
  let values = build_strings(count, [])
  use normalized <- result.try(
    lift(normalize_residuals(list.append(values, values))),
  )
  let big_array = JsonArray(values)
  use bytes <- result.try(lift(canonical_bytes(big_array)))
  use decoded <- result.try(lift(decode_canonical(bytes)))
  let deep = nested(120, JsonNumber("1"))
  all([
    expect_eq(list.length(normalized), count, "distinct residuals"),
    expect_eq(decoded, big_array, "round trip of a large array"),
    expect_eq(
      check.condition_of(canonical_bytes(deep)),
      "number_not_canonical",
      "deep number",
    ),
    expect_eq(bit_array.byte_size(bytes) > 3000, True, "large output"),
  ])
}

fn build_strings(
  count: Int,
  acc: List(json.JsonValue),
) -> List(json.JsonValue) {
  case count {
    0 -> acc
    _ -> build_strings(count - 1, [JsonString(int_text(count)), ..acc])
  }
}

fn int_text(value: Int) -> String {
  case value < 10 {
    True -> digit_text(value)
    False -> int_text(value / 10) <> digit_text(value % 10)
  }
}

fn digit_text(value: Int) -> String {
  case value {
    0 -> "0"
    1 -> "1"
    2 -> "2"
    3 -> "3"
    4 -> "4"
    5 -> "5"
    6 -> "6"
    7 -> "7"
    8 -> "8"
    _ -> "9"
  }
}

fn nested(depth: Int, inner: json.JsonValue) -> json.JsonValue {
  case depth {
    0 -> inner
    _ -> nested(depth - 1, JsonArray([inner]))
  }
}

fn brackets(depth: Int) -> BitArray {
  utf8(repeat("[", depth, "") <> repeat("]", depth, ""))
}

fn objects(depth: Int) -> BitArray {
  utf8(repeat("{\"a\":", depth, "") <> "null" <> repeat("}", depth, ""))
}

fn alternating(depth: Int) -> String {
  case depth {
    0 -> "null"
    _ -> {
      let #(head, tail) = case depth % 2 {
        0 -> #("[", "]")
        _ -> #("{\"a\":", "}")
      }
      head <> alternating(depth - 1) <> tail
    }
  }
}

fn decode_depth_limit() -> Outcome {
  all([
    expect_eq(
      check.condition_of(decode_canonical(brackets(128))),
      "ok",
      "128 arrays",
    ),
    expect_eq(
      check.condition_of(decode_canonical(brackets(129))),
      "parse_failed",
      "129 arrays",
    ),
    expect_eq(
      check.condition_of(decode_canonical(objects(128))),
      "ok",
      "128 objects",
    ),
    expect_eq(
      check.condition_of(decode_canonical(objects(129))),
      "parse_failed",
      "129 objects",
    ),
    expect_eq(
      check.condition_of(decode_canonical(utf8(alternating(128)))),
      "ok",
      "128 alternating",
    ),
    expect_eq(
      check.condition_of(decode_canonical(utf8(alternating(129)))),
      "parse_failed",
      "129 alternating",
    ),
  ])
}
