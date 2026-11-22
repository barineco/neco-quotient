import check.{
  type Outcome, all, certificate, expect_eq, lift, set_field, text, utf8,
}
import gleam/dict
import gleam/result
import neco_quotient_encoding/canonical.{
  canonical_bytes, decode_canonical, normalize_residuals,
}
import neco_quotient_encoding/certificate.{
  type CertificateWire, type ProjectionDigestWire, CertificateWire,
  ProjectionDigestWire, WithinRuntime, from_value, to_value,
}
import neco_quotient_encoding/json.{type JsonValue, JsonArray, JsonObject}

pub fn tests() -> List(#(String, fn() -> Outcome)) {
  [
    #("decode_then_encode_preserves_bytes", decode_then_encode_preserves_bytes),
    #(
      "digest_names_are_read_from_object_keys_in_any_input_order",
      digest_names_are_read_from_object_keys_in_any_input_order,
    ),
    #(
      "projection_digest_map_insertion_order_does_not_change_digest",
      projection_digest_map_insertion_order_does_not_change_digest,
    ),
    #(
      "residual_order_does_not_change_digest",
      residual_order_does_not_change_digest,
    ),
    #(
      "digest_object_bytes_are_canonical_without_renormalization",
      digest_object_bytes_are_canonical_without_renormalization,
    ),
  ]
}

fn wire(residuals: List(JsonValue)) -> CertificateWire {
  CertificateWire(
    ..certificate(residuals),
    coordinate: JsonObject([#("axis", text("a"))]),
  )
}

fn digest(fill: String) -> ProjectionDigestWire {
  ProjectionDigestWire(
    digest: repeat(fill, 64, ""),
    scope: WithinRuntime("rust"),
  )
}

fn repeat(piece: String, count: Int, acc: String) -> String {
  case count {
    0 -> acc
    _ -> repeat(piece, count - 1, acc <> piece)
  }
}

fn decode_then_encode_preserves_bytes() -> Outcome {
  let bytes = utf8("{\"a\":[\"x\",null,true],\"b\":{\"c\":\"d\"}}")
  use decoded <- result.try(lift(decode_canonical(bytes)))
  use encoded <- result.try(lift(canonical_bytes(decoded)))
  expect_eq(encoded, bytes, "re-encoded bytes")
}

fn entry(fill: String) -> JsonValue {
  JsonObject([
    #("digest", text(repeat(fill, 64, ""))),
    #("scope", JsonObject([#("within_runtime", text("rust"))])),
  ])
}

fn digest_names_are_read_from_object_keys_in_any_input_order() -> Outcome {
  let forward =
    JsonObject([#("p1", entry("a")), #("p2", entry("b")), #("p3", entry("c"))])
  let reversed =
    JsonObject([#("p3", entry("c")), #("p2", entry("b")), #("p1", entry("a"))])
  use base <- result.try(lift(to_value(wire([]))))
  use first <- result.try(lift(from_value(set_field(base, "digests", forward))))
  use second <- result.try(
    lift(from_value(set_field(base, "digests", reversed))),
  )
  use first_bytes <- result.try(lift(certificate.canonical_bytes(first)))
  use second_bytes <- result.try(lift(certificate.canonical_bytes(second)))
  use first_digest <- result.try(lift(certificate.digest(first)))
  use second_digest <- result.try(lift(certificate.digest(second)))
  all([
    expect_eq(first, second, "wires"),
    expect_eq(first_bytes, second_bytes, "bytes"),
    expect_eq(first_digest, second_digest, "digests"),
  ])
}

fn projection_digest_map_insertion_order_does_not_change_digest() -> Outcome {
  let one =
    CertificateWire(
      ..wire([]),
      digests: dict.new()
        |> dict.insert("p1", digest("a"))
        |> dict.insert("p3", digest("c"))
        |> dict.insert("p2", digest("b")),
    )
  let two =
    CertificateWire(
      ..wire([]),
      digests: dict.new()
        |> dict.insert("p3", digest("c"))
        |> dict.insert("p2", digest("b"))
        |> dict.insert("p1", digest("a")),
    )
  use one_bytes <- result.try(lift(certificate.canonical_bytes(one)))
  use two_bytes <- result.try(lift(certificate.canonical_bytes(two)))
  use one_digest <- result.try(lift(certificate.digest(one)))
  use two_digest <- result.try(lift(certificate.digest(two)))
  all([
    expect_eq(one_bytes, two_bytes, "bytes"),
    expect_eq(one_digest, two_digest, "digests"),
  ])
}

fn residual_order_does_not_change_digest() -> Outcome {
  let first = JsonObject([#("x", text("1")), #("y", text("2"))])
  let first_permuted = JsonObject([#("y", text("2")), #("x", text("1"))])
  let second = JsonArray([text("z")])
  use left <- result.try(
    lift(normalize_residuals([first, second, first_permuted])),
  )
  use right <- result.try(
    lift(normalize_residuals([second, first_permuted, first])),
  )
  let one = wire(left)
  let two = wire(right)
  use one_bytes <- result.try(lift(certificate.canonical_bytes(one)))
  use two_bytes <- result.try(lift(certificate.canonical_bytes(two)))
  use one_digest <- result.try(lift(certificate.digest(one)))
  use two_digest <- result.try(lift(certificate.digest(two)))
  all([
    expect_eq(one_bytes, two_bytes, "bytes"),
    expect_eq(one_digest, two_digest, "digests"),
  ])
}

fn digest_object_bytes_are_canonical_without_renormalization() -> Outcome {
  let certificate_wire =
    CertificateWire(
      ..wire([]),
      digests: dict.new()
        |> dict.insert("p2", digest("b"))
        |> dict.insert("p1", digest("a")),
    )
  use bytes <- result.try(lift(certificate.canonical_bytes(certificate_wire)))
  use decoded <- result.try(lift(decode_canonical(bytes)))
  use encoded <- result.try(lift(canonical_bytes(decoded)))
  expect_eq(encoded, bytes, "re-encoded bytes")
}
