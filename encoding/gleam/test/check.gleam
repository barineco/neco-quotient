import gleam/bit_array
import gleam/dict
import gleam/list
import gleam/result
import gleam/string
import neco_quotient_encoding/certificate.{
  type CertificateWire, CertificateWire, SourceRefWire,
}
import neco_quotient_encoding/failure.{
  type EncodingFailure, EncodingFailure, condition_name,
}
import neco_quotient_encoding/json.{
  type JsonValue, JsonNull, JsonObject, JsonString,
}

pub type Outcome =
  Result(Nil, String)

pub fn expect(condition: Bool, message: String) -> Outcome {
  case condition {
    True -> Ok(Nil)
    False -> Error(message)
  }
}

pub fn expect_eq(actual: a, expected: a, message: String) -> Outcome {
  expect(
    actual == expected,
    message
      <> ": got "
      <> string.inspect(actual)
      <> ", want "
      <> string.inspect(expected),
  )
}

pub fn all(checks: List(Outcome)) -> Outcome {
  list.fold(checks, Ok(Nil), fn(previous, next) {
    result.try(previous, fn(_) { next })
  })
}

pub fn describe(failure: EncodingFailure) -> String {
  failure.operation <> ":" <> condition_name(failure)
}

pub fn lift(value: Result(a, EncodingFailure)) -> Result(a, String) {
  result.map_error(value, describe)
}

pub fn condition_of(value: Result(a, EncodingFailure)) -> String {
  case value {
    Ok(_) -> "ok"
    Error(failure) -> condition_name(failure)
  }
}

pub fn failure_of(
  value: Result(a, EncodingFailure),
) -> Result(EncodingFailure, String) {
  case value {
    Ok(_) -> Error("expected a failure, got a success")
    Error(failure) -> Ok(failure)
  }
}

pub fn text(value: String) -> JsonValue {
  JsonString(value)
}

pub fn utf8(value: String) -> BitArray {
  bit_array.from_string(value)
}

pub fn certificate(residuals: List(JsonValue)) -> CertificateWire {
  CertificateWire(
    rule_revision: "r",
    source: SourceRefWire(identity: "s", revision: "v"),
    coordinate: JsonNull,
    digests: dict.new(),
    residuals: residuals,
    observations: JsonNull,
    evidence: JsonNull,
  )
}

pub fn set_field(
  value: JsonValue,
  key: String,
  replacement: JsonValue,
) -> JsonValue {
  case value {
    JsonObject(fields) ->
      JsonObject(
        list.map(fields, fn(field) {
          case field.0 == key {
            True -> #(key, replacement)
            False -> field
          }
        }),
      )
    other -> other
  }
}

pub fn push_field(
  value: JsonValue,
  key: String,
  child: JsonValue,
) -> JsonValue {
  case value {
    JsonObject(fields) -> JsonObject(list.append(fields, [#(key, child)]))
    other -> other
  }
}

pub fn failure_matches(
  value: Result(a, EncodingFailure),
  operation: String,
  matches: fn(EncodingFailure) -> Bool,
  message: String,
) -> Outcome {
  case value {
    Ok(_) -> Error(message <> ": expected a failure")
    Error(EncodingFailure(operation: actual, ..) as failure) ->
      expect(
        actual == operation && matches(failure),
        message <> ": got " <> string.inspect(failure),
      )
  }
}
