import gleam/dict.{type Dict}
import gleam/list
import gleam/result
import gleam/set.{type Set}
import gleam/string
import neco_quotient_encoding/canonical
import neco_quotient_encoding/digest as sha
import neco_quotient_encoding/failure.{
  type EncodingFailure, DuplicateKey, MissingField, ResidualsNotNormalized,
  UnexpectedShape, UnknownField,
}
import neco_quotient_encoding/json.{
  type JsonValue, JsonArray, JsonBool, JsonNull, JsonNumber, JsonObject,
  JsonString,
}

const rule_revision_name = "rule_revision"

const source_name = "source"

const identity_name = "identity"

const revision_name = "revision"

const coordinate_name = "coordinate"

const digests_name = "digests"

const digest_name = "digest"

const scope_name = "scope"

const within_runtime_name = "within_runtime"

const cross_language_name = "cross_language"

const residuals_name = "residuals"

const observations_name = "observations"

const evidence_name = "evidence"

const from_value_operation = "from_value"

const to_value_operation = "to_value"

pub type DigestScope {
  WithinRuntime(String)
  CrossLanguage(String)
}

pub type ProjectionDigestWire {
  ProjectionDigestWire(digest: String, scope: DigestScope)
}

pub type SourceRefWire {
  SourceRefWire(identity: String, revision: String)
}

pub type CertificateWire {
  CertificateWire(
    rule_revision: String,
    source: SourceRefWire,
    coordinate: JsonValue,
    digests: Dict(String, ProjectionDigestWire),
    residuals: List(JsonValue),
    observations: JsonValue,
    evidence: JsonValue,
  )
}

pub fn to_value(wire: CertificateWire) -> Result(JsonValue, EncodingFailure) {
  use _ <- result.try(require_normalized_residuals(
    wire.residuals,
    to_value_operation,
  ))
  Ok(
    JsonObject([
      #(rule_revision_name, JsonString(wire.rule_revision)),
      #(source_name, source_to_value(wire.source)),
      #(coordinate_name, wire.coordinate),
      #(digests_name, digests_to_value(wire.digests)),
      #(residuals_name, JsonArray(wire.residuals)),
      #(observations_name, wire.observations),
      #(evidence_name, wire.evidence),
    ]),
  )
}

pub fn from_value(
  value: JsonValue,
) -> Result(CertificateWire, EncodingFailure) {
  use _ <- result.try(
    ensure_keys(value, "certificate", [
      rule_revision_name,
      source_name,
      coordinate_name,
      digests_name,
      residuals_name,
      observations_name,
      evidence_name,
    ]),
  )
  use digests_value <- result.try(field(value, digests_name))
  use digests <- result.try(digests_from_value(digests_value))
  use residuals <- result.try(array_field(value, residuals_name))
  use _ <- result.try(require_normalized_residuals(
    residuals,
    from_value_operation,
  ))
  use coordinate <- result.try(field(value, coordinate_name))
  use observations <- result.try(field(value, observations_name))
  use evidence <- result.try(field(value, evidence_name))
  use _ <- result.try(require_canonical(coordinate, from_value_operation))
  use _ <- result.try(require_canonical(observations, from_value_operation))
  use _ <- result.try(require_canonical(evidence, from_value_operation))
  use rule_revision <- result.try(string_field(value, rule_revision_name))
  use source_value <- result.try(field(value, source_name))
  use source <- result.try(source_from_value(source_value))
  Ok(CertificateWire(
    rule_revision: rule_revision,
    source: source,
    coordinate: coordinate,
    digests: digests,
    residuals: residuals,
    observations: observations,
    evidence: evidence,
  ))
}

pub fn canonical_bytes(
  wire: CertificateWire,
) -> Result(BitArray, EncodingFailure) {
  use value <- result.try(
    to_value(wire)
    |> result.map_error(fn(inner) { failure.wrap("canonical_bytes", inner) }),
  )
  canonical.canonical_bytes(value)
  |> result.map_error(fn(inner) { failure.wrap("canonical_bytes", inner) })
}

pub fn digest(wire: CertificateWire) -> Result(String, EncodingFailure) {
  canonical_bytes(wire)
  |> result.try(sha.sha256_hex)
  |> result.map_error(fn(inner) { failure.wrap("digest", inner) })
}

fn require_normalized_residuals(
  residuals: List(JsonValue),
  operation: String,
) -> Result(Nil, EncodingFailure) {
  use normalized <- result.try(
    canonical.normalize_residuals(residuals)
    |> result.map_error(fn(inner) { failure.wrap(operation, inner) }),
  )
  case normalized == residuals {
    True -> Ok(Nil)
    False -> {
      use expected <- result.try(
        canonical.canonical_bytes(JsonArray(normalized))
        |> result.map_error(fn(inner) { failure.wrap(operation, inner) }),
      )
      use actual <- result.try(
        canonical.canonical_bytes(JsonArray(residuals))
        |> result.map_error(fn(inner) { failure.wrap(operation, inner) }),
      )
      Error(failure.new(
        operation,
        ResidualsNotNormalized(expected: expected, actual: actual),
      ))
    }
  }
}

fn require_canonical(
  value: JsonValue,
  operation: String,
) -> Result(Nil, EncodingFailure) {
  canonical.canonical_bytes(value)
  |> result.map(fn(_) { Nil })
  |> result.map_error(fn(inner) { failure.wrap(operation, inner) })
}

fn source_to_value(source: SourceRefWire) -> JsonValue {
  JsonObject([
    #(identity_name, JsonString(source.identity)),
    #(revision_name, JsonString(source.revision)),
  ])
}

fn source_from_value(
  value: JsonValue,
) -> Result(SourceRefWire, EncodingFailure) {
  use _ <- result.try(
    ensure_keys(value, source_name, [
      identity_name,
      revision_name,
    ]),
  )
  use identity <- result.try(string_field(value, identity_name))
  use revision <- result.try(string_field(value, revision_name))
  Ok(SourceRefWire(identity: identity, revision: revision))
}

fn digests_to_value(digests: Dict(String, ProjectionDigestWire)) -> JsonValue {
  dict.to_list(digests)
  |> list.sort(fn(left, right) { string.compare(left.0, right.0) })
  |> list.map(fn(entry) { #(entry.0, digest_to_value(entry.1)) })
  |> JsonObject
}

fn digest_to_value(digest: ProjectionDigestWire) -> JsonValue {
  let scope = case digest.scope {
    WithinRuntime(name) ->
      JsonObject([#(within_runtime_name, JsonString(name))])
    CrossLanguage(name) ->
      JsonObject([#(cross_language_name, JsonString(name))])
  }
  JsonObject([
    #(digest_name, JsonString(digest.digest)),
    #(scope_name, scope),
  ])
}

fn digests_from_value(
  value: JsonValue,
) -> Result(Dict(String, ProjectionDigestWire), EncodingFailure) {
  use fields <- result.try(object_fields(value, digests_name))
  use _ <- result.try(reject_duplicate_keys(fields, digests_name))
  digest_entries(fields, [])
  |> result.map(dict.from_list)
}

fn digest_entries(
  fields: List(#(String, JsonValue)),
  acc: List(#(String, ProjectionDigestWire)),
) -> Result(List(#(String, ProjectionDigestWire)), EncodingFailure) {
  case fields {
    [] -> Ok(list.reverse(acc))
    [#(name, entry), ..rest] ->
      case digest_from_value(entry) {
        Ok(parsed) -> digest_entries(rest, [#(name, parsed), ..acc])
        Error(inner) -> Error(inner)
      }
  }
}

fn digest_from_value(
  value: JsonValue,
) -> Result(ProjectionDigestWire, EncodingFailure) {
  use _ <- result.try(
    ensure_keys(value, digest_name, [digest_name, scope_name]),
  )
  use text <- result.try(string_field(value, digest_name))
  use scope_value <- result.try(field(value, scope_name))
  use scope <- result.try(scope_from_value(scope_value))
  Ok(ProjectionDigestWire(digest: text, scope: scope))
}

fn scope_from_value(value: JsonValue) -> Result(DigestScope, EncodingFailure) {
  use _ <- result.try(
    ensure_keys(value, scope_name, [
      within_runtime_name,
      cross_language_name,
    ]),
  )
  use fields <- result.try(object_fields(value, scope_name))
  case fields {
    [#(key, JsonString(name))] if key == within_runtime_name ->
      Ok(WithinRuntime(name))
    [#(key, JsonString(name))] if key == cross_language_name ->
      Ok(CrossLanguage(name))
    _ ->
      Error(shape_failure(
        value,
        scope_name,
        "object with one of within_runtime or cross_language",
      ))
  }
}

fn kind_name(value: JsonValue) -> String {
  case value {
    JsonNull -> "null"
    JsonBool(_) -> "bool"
    JsonNumber(_) -> "number"
    JsonString(_) -> "string"
    JsonArray(_) -> "array"
    JsonObject(_) -> "object"
  }
}

fn shape_failure(
  value: JsonValue,
  field: String,
  expected: String,
) -> EncodingFailure {
  failure.new(
    from_value_operation,
    UnexpectedShape(field: field, expected: expected, actual: kind_name(value)),
  )
}

fn reject_duplicate_keys(
  fields: List(#(String, JsonValue)),
  path: String,
) -> Result(Nil, EncodingFailure) {
  reject_duplicates_loop(fields, path, set.new())
}

fn reject_duplicates_loop(
  fields: List(#(String, JsonValue)),
  path: String,
  seen: Set(String),
) -> Result(Nil, EncodingFailure) {
  case fields {
    [] -> Ok(Nil)
    [#(key, _), ..rest] ->
      case set.contains(seen, key) {
        True ->
          Error(failure.new(
            from_value_operation,
            DuplicateKey(path: path, key: key),
          ))
        False -> reject_duplicates_loop(rest, path, set.insert(seen, key))
      }
  }
}

fn ensure_keys(
  value: JsonValue,
  name: String,
  known: List(String),
) -> Result(Nil, EncodingFailure) {
  use fields <- result.try(object_fields(value, name))
  let #(before, unknown) = split_at_unknown(fields, known, [])
  use _ <- result.try(reject_duplicate_keys(before, name))
  case unknown {
    Ok(key) ->
      Error(failure.new(from_value_operation, UnknownField(field: key)))
    Error(Nil) -> Ok(Nil)
  }
}

fn split_at_unknown(
  fields: List(#(String, JsonValue)),
  known: List(String),
  before: List(#(String, JsonValue)),
) -> #(List(#(String, JsonValue)), Result(String, Nil)) {
  case fields {
    [] -> #(list.reverse(before), Error(Nil))
    [#(key, child), ..rest] ->
      case list.contains(known, key) {
        True -> split_at_unknown(rest, known, [#(key, child), ..before])
        False -> #(list.reverse(before), Ok(key))
      }
  }
}

fn object_fields(
  value: JsonValue,
  name: String,
) -> Result(List(#(String, JsonValue)), EncodingFailure) {
  case value {
    JsonObject(fields) -> Ok(fields)
    _ -> Error(shape_failure(value, name, "object"))
  }
}

fn field(
  object: JsonValue,
  name: String,
) -> Result(JsonValue, EncodingFailure) {
  let found = case object {
    JsonObject(fields) -> find_field(fields, name)
    _ -> Error(Nil)
  }
  case found {
    Ok(value) -> Ok(value)
    Error(Nil) ->
      Error(failure.new(from_value_operation, MissingField(field: name)))
  }
}

fn find_field(
  fields: List(#(String, JsonValue)),
  name: String,
) -> Result(JsonValue, Nil) {
  case fields {
    [] -> Error(Nil)
    [#(key, value), ..rest] ->
      case key == name {
        True -> Ok(value)
        False -> find_field(rest, name)
      }
  }
}

fn string_field(
  object: JsonValue,
  name: String,
) -> Result(String, EncodingFailure) {
  use value <- result.try(field(object, name))
  case value {
    JsonString(text) -> Ok(text)
    _ -> Error(shape_failure(value, name, "string"))
  }
}

fn array_field(
  object: JsonValue,
  name: String,
) -> Result(List(JsonValue), EncodingFailure) {
  use value <- result.try(field(object, name))
  case value {
    JsonArray(items) -> Ok(items)
    _ -> Error(shape_failure(value, name, "array"))
  }
}
