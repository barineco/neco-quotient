import check.{
  type Outcome, all, certificate, condition_of, expect, expect_eq,
  failure_matches, failure_of, lift, push_field, set_field, text, utf8,
}
import gleam/list
import gleam/result
import neco_quotient_encoding/canonical.{canonical_bytes, decode_canonical}
import neco_quotient_encoding/certificate.{CertificateWire, from_value, to_value}
import neco_quotient_encoding/failure.{
  DuplicateKey, MissingField, NumberNotCanonical, ResidualsNotNormalized,
  UnexpectedShape, UnknownField,
}
import neco_quotient_encoding/json.{
  type JsonValue, JsonArray, JsonNull, JsonNumber, JsonObject,
}

pub fn tests() -> List(#(String, fn() -> Outcome)) {
  [
    #("number_is_rejected", number_is_rejected),
    #("duplicate_key_is_rejected", duplicate_key_is_rejected),
    #(
      "number_in_decoded_bytes_is_rejected",
      number_in_decoded_bytes_is_rejected,
    ),
    #("non_canonical_escape_is_rejected", non_canonical_escape_is_rejected),
    #(
      "duplicate_key_is_rejected_by_decode",
      duplicate_key_is_rejected_by_decode,
    ),
    #("whitespace_is_not_canonical", whitespace_is_not_canonical),
    #("unsorted_keys_are_not_canonical", unsorted_keys_are_not_canonical),
    #("missing_field_is_reported", missing_field_is_reported),
    #("unknown_field_is_rejected_by_from_value", unknown_field_is_rejected),
    #(
      "unexpected_shape_reports_observed_kind",
      unexpected_shape_reports_observed_kind,
    ),
    #(
      "non_normal_residuals_are_rejected_by_to_value",
      non_normal_residuals_are_rejected_by_to_value,
    ),
    #(
      "duplicate_key_certificate_is_rejected_by_from_value",
      duplicate_key_certificate_is_rejected_by_from_value,
    ),
    #(
      "non_normal_residuals_are_rejected_by_from_value",
      non_normal_residuals_are_rejected_by_from_value,
    ),
    #(
      "number_in_coordinate_is_rejected_by_from_value",
      number_in_coordinate_is_rejected_by_from_value,
    ),
    #(
      "digests_as_array_are_rejected_by_from_value",
      digests_as_array_are_rejected_by_from_value,
    ),
    #(
      "duplicate_digest_name_is_rejected_before_map_conversion",
      duplicate_digest_name_is_rejected_before_map_conversion,
    ),
    #(
      "projection_field_inside_a_digest_entry_is_rejected",
      projection_field_inside_a_digest_entry_is_rejected,
    ),
    #(
      "digest_entry_without_scope_is_reported_as_missing",
      digest_entry_without_scope_is_reported_as_missing,
    ),
    #(
      "digest_scope_with_two_kinds_is_rejected",
      digest_scope_with_two_kinds_is_rejected,
    ),
    #(
      "number_in_observations_is_rejected_by_from_value",
      number_in_observations_is_rejected_by_from_value,
    ),
    #(
      "number_in_evidence_is_rejected_by_from_value",
      number_in_evidence_is_rejected_by_from_value,
    ),
    #(
      "number_in_residual_is_rejected_by_from_value",
      number_in_residual_is_rejected_by_from_value,
    ),
    #(
      "number_in_coordinate_fails_canonical_bytes_and_digest",
      number_in_coordinate_fails_canonical_bytes_and_digest,
    ),
  ]
}

fn digest_value(fill: String) -> JsonValue {
  JsonObject([
    #("digest", text(string_repeat(fill, 64))),
    #("scope", JsonObject([#("within_runtime", text("rust"))])),
  ])
}

fn string_repeat(piece: String, count: Int) -> String {
  list.repeat(piece, count) |> list.fold("", fn(acc, item) { acc <> item })
}

fn base_value() -> Result(JsonValue, String) {
  lift(to_value(certificate([])))
}

fn number_is_rejected() -> Outcome {
  all([
    expect_eq(
      condition_of(canonical_bytes(JsonNumber("1"))),
      "number_not_canonical",
      "top level number",
    ),
    expect_eq(
      condition_of(canonical_bytes(JsonObject([#("n", JsonNumber("2.5"))]))),
      "number_not_canonical",
      "nested number",
    ),
  ])
}

fn duplicate_key_is_rejected() -> Outcome {
  let object = JsonObject([#("a", text("x")), #("a", text("y"))])
  failure_matches(
    canonical_bytes(object),
    "canonical_bytes",
    fn(failure) {
      case failure.condition {
        DuplicateKey(key: "a", ..) -> True
        _ -> False
      }
    },
    "duplicate key",
  )
}

fn number_in_decoded_bytes_is_rejected() -> Outcome {
  expect_eq(
    condition_of(decode_canonical(utf8("{\"n\":1}"))),
    "number_not_canonical",
    "decoded number",
  )
}

fn non_canonical_escape_is_rejected() -> Outcome {
  expect_eq(
    condition_of(decode_canonical(utf8("{\"a\":\"\\u0041\"}"))),
    "not_canonical",
    "escape",
  )
}

fn duplicate_key_is_rejected_by_decode() -> Outcome {
  expect_eq(
    condition_of(decode_canonical(utf8("{\"a\":\"x\",\"a\":\"y\"}"))),
    "duplicate_key",
    "decode duplicate",
  )
}

fn whitespace_is_not_canonical() -> Outcome {
  expect_eq(
    condition_of(decode_canonical(utf8("{ \"a\":\"b\"}"))),
    "not_canonical",
    "whitespace",
  )
}

fn unsorted_keys_are_not_canonical() -> Outcome {
  expect_eq(
    condition_of(decode_canonical(utf8("{\"b\":\"x\",\"a\":\"y\"}"))),
    "not_canonical",
    "unsorted",
  )
}

fn missing_field_is_reported() -> Outcome {
  let value =
    JsonObject([
      #("rule_revision", text("r")),
      #(
        "source",
        JsonObject([#("identity", text("s")), #("revision", text("v"))]),
      ),
      #("coordinate", JsonNull),
      #("digests", JsonObject([])),
      #("residuals", JsonArray([])),
      #("evidence", JsonNull),
    ])
  failure_matches(
    from_value(value),
    "from_value",
    fn(failure) { failure.condition == MissingField(field: "observations") },
    "missing observations",
  )
}

fn unknown_field_is_rejected() -> Outcome {
  use value <- result.try(base_value())
  failure_matches(
    from_value(push_field(value, "extra", JsonNull)),
    "from_value",
    fn(failure) { failure.condition == UnknownField(field: "extra") },
    "unknown extra",
  )
}

fn unexpected_shape_reports_observed_kind() -> Outcome {
  use value <- result.try(base_value())
  let replaced = set_field(value, "rule_revision", JsonNumber("1"))
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) {
      case failure.condition {
        UnexpectedShape(actual: "number", ..) -> True
        _ -> False
      }
    },
    "observed kind",
  )
}

fn non_normal_residuals_are_rejected_by_to_value() -> Outcome {
  let unsorted = [
    JsonObject([#("b", text("2"))]),
    JsonObject([#("a", text("1"))]),
  ]
  expect_eq(
    condition_of(to_value(certificate(unsorted))),
    "residuals_not_normalized",
    "to_value residuals",
  )
}

fn duplicate_key_certificate_is_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  failure_matches(
    from_value(push_field(value, "rule_revision", text("other"))),
    "from_value",
    fn(failure) {
      case failure.condition {
        DuplicateKey(key: "rule_revision", ..) -> True
        _ -> False
      }
    },
    "duplicate certificate field",
  )
}

fn non_normal_residuals_are_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  let replaced =
    set_field(
      value,
      "residuals",
      JsonArray([
        JsonObject([#("b", text("2"))]),
        JsonObject([#("a", text("1"))]),
      ]),
    )
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) {
      case failure.condition {
        ResidualsNotNormalized(..) -> True
        _ -> False
      }
    },
    "from_value residuals",
  )
}

fn number_in_coordinate_is_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  let replaced =
    set_field(value, "coordinate", JsonObject([#("n", JsonNumber("2.5"))]))
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) {
      case failure.condition {
        NumberNotCanonical(..) -> True
        _ -> False
      }
    },
    "number in coordinate",
  )
}

fn digests_as_array_are_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  let replaced =
    set_field(
      value,
      "digests",
      JsonArray([
        JsonObject([
          #("digest", text(string_repeat("a", 64))),
          #("projection", text("p1")),
          #("scope", JsonObject([#("within_runtime", text("rust"))])),
        ]),
      ]),
    )
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) {
      case failure.condition {
        UnexpectedShape(field: "digests", expected: "object", ..) -> True
        _ -> False
      }
    },
    "digests as array",
  )
}

fn duplicate_digest_name_is_rejected_before_map_conversion() -> Outcome {
  use value <- result.try(base_value())
  let replaced =
    set_field(
      value,
      "digests",
      JsonObject([#("p1", digest_value("a")), #("p1", digest_value("b"))]),
    )
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) {
      failure.condition == DuplicateKey(path: "digests", key: "p1")
    },
    "duplicate digest name",
  )
}

fn projection_field_inside_a_digest_entry_is_rejected() -> Outcome {
  use value <- result.try(base_value())
  let entry = push_field(digest_value("a"), "projection", text("p1"))
  let replaced = set_field(value, "digests", JsonObject([#("p1", entry)]))
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) { failure.condition == UnknownField(field: "projection") },
    "projection field",
  )
}

fn digest_entry_without_scope_is_reported_as_missing() -> Outcome {
  use value <- result.try(base_value())
  let entry = JsonObject([#("digest", text(string_repeat("a", 64)))])
  let replaced = set_field(value, "digests", JsonObject([#("p1", entry)]))
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) { failure.condition == MissingField(field: "scope") },
    "scope missing",
  )
}

fn digest_scope_with_two_kinds_is_rejected() -> Outcome {
  use value <- result.try(base_value())
  let scope =
    JsonObject([
      #("within_runtime", text("rust")),
      #("cross_language", text("sha256")),
    ])
  let entry =
    JsonObject([#("digest", text(string_repeat("a", 64))), #("scope", scope)])
  let replaced = set_field(value, "digests", JsonObject([#("p1", entry)]))
  failure_matches(
    from_value(replaced),
    "from_value",
    fn(failure) {
      case failure.condition {
        UnexpectedShape(field: "scope", ..) -> True
        _ -> False
      }
    },
    "two scope kinds",
  )
}

fn assert_number_rejected_by_from_value(value: JsonValue) -> Outcome {
  use failure <- result.try(failure_of(from_value(value)))
  all([
    expect_eq(failure.operation, "from_value", "operation"),
    expect(
      case failure.contributing {
        [first, ..] ->
          case first.condition {
            NumberNotCanonical(..) -> True
            _ -> False
          }
        [] -> False
      },
      "first contributing failure is number_not_canonical",
    ),
  ])
}

fn number_in_observations_is_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  assert_number_rejected_by_from_value(set_field(
    value,
    "observations",
    JsonObject([#("n", JsonNumber("2.5"))]),
  ))
}

fn number_in_evidence_is_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  assert_number_rejected_by_from_value(set_field(
    value,
    "evidence",
    JsonArray([JsonNumber("1")]),
  ))
}

fn number_in_residual_is_rejected_by_from_value() -> Outcome {
  use value <- result.try(base_value())
  assert_number_rejected_by_from_value(set_field(
    value,
    "residuals",
    JsonArray([JsonObject([#("n", JsonNumber("1"))])]),
  ))
}

fn number_in_coordinate_fails_canonical_bytes_and_digest() -> Outcome {
  let wire =
    CertificateWire(
      ..certificate([]),
      coordinate: JsonObject([#("n", JsonNumber("2.5"))]),
    )
  use bytes_failure <- result.try(failure_of(certificate.canonical_bytes(wire)))
  use digest_failure <- result.try(failure_of(certificate.digest(wire)))
  all([
    expect_eq(bytes_failure.operation, "canonical_bytes", "bytes operation"),
    expect(
      bytes_failure.contributing != [],
      "canonical_bytes has a contributing failure",
    ),
    expect_eq(digest_failure.operation, "digest", "digest operation"),
  ])
}
