import check.{type Outcome, all, expect, expect_eq, lift}
import gleam/dict
import gleam/result
import neco_quotient_encoding/canonical.{canonical_bytes, decode_canonical}
import neco_quotient_encoding/certificate.{
  type CertificateWire, CertificateWire, CrossLanguage, ProjectionDigestWire,
  SourceRefWire, WithinRuntime, from_value, to_value,
}
import neco_quotient_encoding/json.{
  JsonArray, JsonBool, JsonNull, JsonObject, JsonString,
}

pub fn tests() -> List(#(String, fn() -> Outcome)) {
  [
    #(
      "certificate_survives_value_and_bytes_roundtrip",
      certificate_survives_value_and_bytes_roundtrip,
    ),
    #(
      "unsorted_coordinate_keys_survive_bytes_roundtrip",
      unsorted_coordinate_keys_survive_bytes_roundtrip,
    ),
    #(
      "digest_map_survives_roundtrip_with_each_scope_kind",
      digest_map_survives_roundtrip_with_each_scope_kind,
    ),
    #(
      "absent_projection_name_is_not_invented_by_roundtrip",
      absent_projection_name_is_not_invented_by_roundtrip,
    ),
  ]
}

fn sample() -> CertificateWire {
  CertificateWire(
    rule_revision: "rule-r1",
    source: SourceRefWire(identity: "source-a", revision: "rev-1"),
    coordinate: JsonObject([
      #("axis", JsonString("a")),
      #("zone", JsonArray([JsonNull, JsonBool(True)])),
    ]),
    digests: dict.from_list([
      #(
        "graph",
        ProjectionDigestWire(
          digest: zeros(64, ""),
          scope: WithinRuntime("rust"),
        ),
      ),
      #(
        "metadata",
        ProjectionDigestWire(
          digest: repeat("f", 64, ""),
          scope: CrossLanguage("scheme-1"),
        ),
      ),
    ]),
    residuals: [
      JsonObject([#("a", JsonString("1")), #("b", JsonString("2"))]),
    ],
    observations: JsonObject([
      #("count", JsonString("2")),
      #("unit", JsonString("m")),
    ]),
    evidence: JsonArray([
      JsonObject([#("id", JsonString("e1")), #("kind", JsonString("k"))]),
    ]),
  )
}

fn zeros(count: Int, acc: String) -> String {
  repeat("0", count, acc)
}

fn repeat(piece: String, count: Int, acc: String) -> String {
  case count {
    0 -> acc
    _ -> repeat(piece, count - 1, acc <> piece)
  }
}

fn certificate_survives_value_and_bytes_roundtrip() -> Outcome {
  let original = sample()
  use value <- result.try(lift(to_value(original)))
  use bytes <- result.try(lift(canonical_bytes(value)))
  use decoded <- result.try(lift(decode_canonical(bytes)))
  use restored <- result.try(lift(from_value(decoded)))
  expect_eq(restored, original, "restored certificate")
}

fn unsorted_coordinate_keys_survive_bytes_roundtrip() -> Outcome {
  let original =
    CertificateWire(
      ..sample(),
      coordinate: JsonObject([
        #("zeta", JsonString("z")),
        #("alpha", JsonString("a")),
      ]),
    )
  use bytes <- result.try(lift(certificate.canonical_bytes(original)))
  use decoded <- result.try(lift(decode_canonical(bytes)))
  use restored <- result.try(lift(from_value(decoded)))
  use restored_bytes <- result.try(lift(certificate.canonical_bytes(restored)))
  expect_eq(restored_bytes, bytes, "restored bytes")
}

fn digest_map_survives_roundtrip_with_each_scope_kind() -> Outcome {
  let original = sample()
  use bytes <- result.try(lift(certificate.canonical_bytes(original)))
  use decoded <- result.try(lift(decode_canonical(bytes)))
  use restored <- result.try(lift(from_value(decoded)))
  all([
    expect_eq(dict.size(restored.digests), 2, "digest count"),
    expect_eq(
      dict.get(restored.digests, "metadata"),
      dict.get(original.digests, "metadata"),
      "metadata",
    ),
    expect_eq(
      dict.get(restored.digests, "graph"),
      dict.get(original.digests, "graph"),
      "graph",
    ),
  ])
}

fn absent_projection_name_is_not_invented_by_roundtrip() -> Outcome {
  let original =
    CertificateWire(
      ..sample(),
      digests: dict.delete(sample().digests, "metadata"),
    )
  use bytes <- result.try(lift(certificate.canonical_bytes(original)))
  use decoded <- result.try(lift(decode_canonical(bytes)))
  use restored <- result.try(lift(from_value(decoded)))
  all([
    expect_eq(dict.size(restored.digests), 1, "digest count"),
    expect(
      !dict.has_key(restored.digests, "metadata"),
      "metadata is not invented",
    ),
  ])
}
