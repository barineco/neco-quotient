import check.{type Outcome}
import gleam/bit_array
import gleam/dict
import gleam/dynamic.{type Dynamic}
import gleam/int
import gleam/io
import gleam/list
import gleam/result
import gleam/string
import neco_quotient_encoding/canonical.{
  canonical_bytes, decode_canonical, normalize_residuals,
}
import neco_quotient_encoding/certificate.{
  type CertificateWire, type DigestScope, CertificateWire, CrossLanguage,
  ProjectionDigestWire, SourceRefWire, WithinRuntime,
}
import neco_quotient_encoding/digest.{sha256_hex}
import neco_quotient_encoding/failure.{
  type EncodingCondition, type EncodingFailure, DuplicateKey, MessageTooLong,
  MissingField, NotCanonical, NumberNotCanonical, Parse, ResidualsNotNormalized,
  UnexpectedShape, UnknownField, condition_name,
}
import neco_quotient_encoding/json.{
  type JsonValue, JsonArray, JsonBool, JsonNull, JsonNumber, JsonObject,
  JsonString,
}

const expected_count = 2196

@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, Dynamic)

fn read_text(name: String) -> String {
  let assert Ok(bytes) =
    read_file("../../comparison/canonical-encoding/" <> name)
  let assert Ok(text) = bit_array.to_string(bytes)
  text
}

pub fn run() -> Outcome {
  let cases = items(read_json(read_text("cases.json")))
  let expected = items(read_json(read_text("rust-outcomes.json")))
  let by_name =
    list.fold(expected, dict.new(), fn(acc, outcome) {
      dict.insert(acc, text(field(outcome, "name")), outcome)
    })
  let differences =
    list.filter_map(cases, fn(case_) {
      let name = text(field(case_, "name"))
      let actual = outcome_of(case_)
      case dict.get(by_name, name) {
        Ok(wanted) ->
          case json_equal(actual, wanted) {
            True -> Error(Nil)
            False -> Ok(#(name, actual, wanted))
          }
        Error(Nil) -> Ok(#(name, actual, JsonNull))
      }
    })
  let compared = list.length(cases)
  let difference_count = list.length(differences)
  io.println(
    "comparison: compared="
    <> int.to_string(compared)
    <> " expected_entries="
    <> int.to_string(list.length(expected))
    <> " differences="
    <> int.to_string(difference_count),
  )
  differences
  |> list.take(10)
  |> list.each(fn(difference) { io.println("  differs: " <> difference.0) })
  case differences {
    [#(name, actual, wanted), ..] -> {
      io.println("  first actual: " <> render(actual))
      io.println("  first wanted: " <> render(wanted))
      io.println("  name: " <> name)
    }
    [] -> Nil
  }
  case
    compared == expected_count
    && list.length(expected) == expected_count
    && difference_count == 0
  {
    True -> Ok(Nil)
    False ->
      Error(
        "comparison failed: compared="
        <> int.to_string(compared)
        <> " differences="
        <> int.to_string(difference_count),
      )
  }
}

fn render(value: JsonValue) -> String {
  case canonical_bytes(value) {
    Ok(bytes) -> result.unwrap(bit_array.to_string(bytes), "<bytes>")
    Error(failure) -> "<unrenderable " <> condition_name(failure) <> ">"
  }
}

// The files are read with the package's own parser. A document that is not
// canonical is reported as `not_canonical` together with the canonical bytes of
// the parsed value, and those bytes are decoded in a second step.
fn read_json(source: String) -> JsonValue {
  case decode_canonical(bit_array.from_string(source)) {
    Ok(value) -> value
    Error(failure) ->
      case failure.condition {
        NotCanonical(expected: expected, ..) -> {
          let assert Ok(value) = decode_canonical(expected)
          value
        }
        _ -> panic as { "cannot read the data: " <> condition_name(failure) }
      }
  }
}

fn json_equal(left: JsonValue, right: JsonValue) -> Bool {
  case left, right {
    JsonNull, JsonNull -> True
    JsonBool(a), JsonBool(b) -> a == b
    JsonString(a), JsonString(b) -> a == b
    JsonNumber(a), JsonNumber(b) -> a == b
    JsonArray(a), JsonArray(b) -> lists_equal(a, b)
    JsonObject(a), JsonObject(b) ->
      list.length(a) == list.length(b)
      && list.all(a, fn(pair) {
        case list.key_find(b, pair.0) {
          Ok(other) -> json_equal(pair.1, other)
          Error(Nil) -> False
        }
      })
    _, _ -> False
  }
}

fn lists_equal(left: List(JsonValue), right: List(JsonValue)) -> Bool {
  case left, right {
    [], [] -> True
    [a, ..rest_a], [b, ..rest_b] ->
      json_equal(a, b) && lists_equal(rest_a, rest_b)
    _, _ -> False
  }
}

fn field(object: JsonValue, key: String) -> JsonValue {
  case object {
    JsonObject(fields) ->
      case list.key_find(fields, key) {
        Ok(value) -> value
        Error(Nil) -> panic as { "missing field " <> key }
      }
    _ -> panic as { "not an object when reading " <> key }
  }
}

fn text(value: JsonValue) -> String {
  case value {
    JsonString(text) -> text
    _ -> panic as "the value is not a string"
  }
}

fn items(value: JsonValue) -> List(JsonValue) {
  case value {
    JsonArray(values) -> values
    _ -> panic as "the value is not an array"
  }
}

fn hex_of(bytes: BitArray) -> String {
  string.lowercase(bit_array.base16_encode(bytes))
}

fn bytes_of_hex(hex: String) -> BitArray {
  let assert Ok(bytes) = bit_array.base16_decode(string.uppercase(hex))
  bytes
}

fn tree_to_json(tree: JsonValue) -> JsonValue {
  case text(field(tree, "t")) {
    "null" -> JsonNull
    "true" -> JsonBool(True)
    "false" -> JsonBool(False)
    "string" -> JsonString(text(field(tree, "v")))
    "number" -> JsonNumber(text(field(tree, "v")))
    "array" -> JsonArray(list.map(items(field(tree, "v")), tree_to_json))
    "object" ->
      JsonObject(
        list.map(items(field(tree, "v")), fn(pair) {
          let assert [key, child] = items(pair)
          #(text(key), tree_to_json(child))
        }),
      )
    other -> panic as { "unknown tree kind " <> other }
  }
}

fn tagged(kind: String, value: Result(JsonValue, Nil)) -> JsonValue {
  case value {
    Ok(inner) -> JsonObject([#("t", JsonString(kind)), #("v", inner)])
    Error(Nil) -> JsonObject([#("t", JsonString(kind))])
  }
}

fn json_to_tree(value: JsonValue) -> JsonValue {
  case value {
    JsonNull -> tagged("null", Error(Nil))
    JsonBool(True) -> tagged("true", Error(Nil))
    JsonBool(False) -> tagged("false", Error(Nil))
    JsonNumber(notation) -> tagged("number", Ok(JsonString(notation)))
    JsonString(text) -> tagged("string", Ok(JsonString(text)))
    JsonArray(values) ->
      tagged("array", Ok(JsonArray(list.map(values, json_to_tree))))
    JsonObject(fields) ->
      tagged(
        "object",
        Ok(
          JsonArray(
            list.map(fields, fn(pair) {
              JsonArray([JsonString(pair.0), json_to_tree(pair.1)])
            }),
          ),
        ),
      )
  }
}

fn strings_of(pairs: List(#(String, String))) -> JsonValue {
  JsonObject(list.map(pairs, fn(pair) { #(pair.0, JsonString(pair.1)) }))
}

fn fields_json(condition: EncodingCondition) -> JsonValue {
  case condition {
    NumberNotCanonical(path: path) -> strings_of([#("path", path)])
    DuplicateKey(path: path, key: key) ->
      strings_of([#("path", path), #("key", key)])
    NotCanonical(expected: expected, actual: actual) ->
      strings_of([#("expected", hex_of(expected)), #("actual", hex_of(actual))])
    Parse(..) -> JsonObject([])
    MissingField(field: name) -> strings_of([#("field", name)])
    UnknownField(field: name) -> strings_of([#("field", name)])
    UnexpectedShape(field: name, expected: expected, actual: actual) ->
      strings_of([
        #("field", name),
        #("expected", expected),
        #("actual", actual),
      ])
    ResidualsNotNormalized(expected: expected, actual: actual) ->
      strings_of([#("expected", hex_of(expected)), #("actual", hex_of(actual))])
    MessageTooLong(length: length, maximum: maximum) ->
      strings_of([
        #("length", int.to_string(length)),
        #("maximum", int.to_string(maximum)),
      ])
  }
}

fn failure_json(failure: EncodingFailure) -> JsonValue {
  JsonObject([
    #("operation", JsonString(failure.operation)),
    #("condition", JsonString(condition_name(failure))),
    #("fields", fields_json(failure.condition)),
    #("contributing", JsonArray(list.map(failure.contributing, failure_json))),
  ])
}

fn certificate_ok(wire: CertificateWire) -> Result(JsonValue, EncodingFailure) {
  use value <- result.try(certificate.to_value(wire))
  use bytes <- result.try(certificate.canonical_bytes(wire))
  use digest <- result.try(certificate.digest(wire))
  Ok(
    JsonObject([
      #("value", json_to_tree(value)),
      #("bytes", JsonString(hex_of(bytes))),
      #("digest", JsonString(digest)),
    ]),
  )
}

fn scope_of(pair: JsonValue) -> DigestScope {
  let assert [kind, name] = items(pair)
  case text(kind) {
    "within_runtime" -> WithinRuntime(text(name))
    "cross_language" -> CrossLanguage(text(name))
    other -> panic as { "unknown scope kind " <> other }
  }
}

fn wire_of(input: JsonValue) -> CertificateWire {
  let source = field(input, "source")
  let digests =
    list.fold(items(field(input, "digests")), dict.new(), fn(acc, entry) {
      let assert [name, body] = items(entry)
      dict.insert(
        acc,
        text(name),
        ProjectionDigestWire(
          digest: text(field(body, "digest")),
          scope: scope_of(field(body, "scope")),
        ),
      )
    })
  CertificateWire(
    rule_revision: text(field(input, "rule_revision")),
    source: SourceRefWire(
      identity: text(field(source, "identity")),
      revision: text(field(source, "revision")),
    ),
    coordinate: tree_to_json(field(input, "coordinate")),
    digests: digests,
    residuals: list.map(items(field(input, "residuals")), tree_to_json),
    observations: tree_to_json(field(input, "observations")),
    evidence: tree_to_json(field(input, "evidence")),
  )
}

fn run_case(
  op: String,
  input: JsonValue,
) -> Result(JsonValue, EncodingFailure) {
  case op {
    "canonical_bytes" -> {
      use bytes <- result.try(canonical_bytes(tree_to_json(input)))
      Ok(JsonObject([#("bytes", JsonString(hex_of(bytes)))]))
    }
    "decode_canonical" -> {
      use value <- result.try(
        decode_canonical(bytes_of_hex(text(field(input, "bytes")))),
      )
      Ok(JsonObject([#("value", json_to_tree(value))]))
    }
    "normalize_residuals" -> {
      let residuals = list.map(items(field(input, "residuals")), tree_to_json)
      use values <- result.try(normalize_residuals(residuals))
      Ok(JsonObject([#("values", JsonArray(list.map(values, json_to_tree)))]))
    }
    "sha256_hex" -> {
      use hex <- result.try(
        sha256_hex(bytes_of_hex(text(field(input, "bytes")))),
      )
      Ok(JsonObject([#("hex", JsonString(hex))]))
    }
    "certificate_from_value" -> {
      use wire <- result.try(certificate.from_value(tree_to_json(input)))
      certificate_ok(wire)
    }
    "certificate_to_value" -> certificate_ok(wire_of(input))
    other -> panic as { "unknown operation " <> other }
  }
}

fn outcome_of(case_: JsonValue) -> JsonValue {
  let name = JsonString(text(field(case_, "name")))
  case run_case(text(field(case_, "op")), field(case_, "input")) {
    Ok(ok) -> JsonObject([#("name", name), #("ok", ok)])
    Error(failure) ->
      JsonObject([#("name", name), #("failure", failure_json(failure))])
  }
}
