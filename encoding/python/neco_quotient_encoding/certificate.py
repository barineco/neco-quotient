from collections.abc import Sequence
from dataclasses import dataclass, field

from .canonical import _unpaired, canonical_bytes, normalize_residuals
from .digest import sha256_hex
from .failure import (
    DuplicateKey,
    EncodingCondition,
    EncodingFailure,
    EncodingResult,
    Err,
    MissingField,
    Ok,
    Parse,
    ResidualsNotNormalized,
    UnexpectedShape,
    UnknownField,
    _Raised,
    _wrap,
)
from .value import (
    JsonArray,
    JsonBool,
    JsonNull,
    JsonNumber,
    JsonObject,
    JsonString,
    JsonValue,
)

RULE_REVISION = "rule_revision"
SOURCE = "source"
IDENTITY = "identity"
REVISION = "revision"
COORDINATE = "coordinate"
DIGESTS = "digests"
DIGEST = "digest"
SCOPE = "scope"
WITHIN_RUNTIME = "within_runtime"
CROSS_LANGUAGE = "cross_language"
RESIDUALS = "residuals"
OBSERVATIONS = "observations"
EVIDENCE = "evidence"

_FROM_VALUE = "from_value"
_TO_VALUE = "to_value"


@dataclass(frozen=True)
class WithinRuntime:
    name: str


@dataclass(frozen=True)
class CrossLanguage:
    name: str


type DigestScope = WithinRuntime | CrossLanguage


@dataclass(frozen=True)
class ProjectionDigestWire:
    digest: str
    scope: DigestScope


@dataclass(frozen=True)
class SourceRefWire:
    identity: str
    revision: str


@dataclass
class CertificateWire:
    rule_revision: str
    source: SourceRefWire
    coordinate: JsonValue
    digests: dict[str, ProjectionDigestWire]
    residuals: tuple[JsonValue, ...]
    observations: JsonValue
    evidence: JsonValue

    def to_value(self) -> EncodingResult[JsonValue]:
        try:
            return Ok(_to_value(self))
        except _Raised as raised:
            return Err(raised.failure)

    @staticmethod
    def from_value(value: JsonValue) -> EncodingResult[CertificateWire]:
        try:
            return Ok(_from_value(value))
        except _Raised as raised:
            return Err(raised.failure)

    def canonical_bytes(self) -> EncodingResult[bytes]:
        value = self.to_value()
        if isinstance(value, Err):
            return Err(_wrap("canonical_bytes", value.failure))
        encoded = canonical_bytes(value.value)
        if isinstance(encoded, Err):
            return Err(_wrap("canonical_bytes", encoded.failure))
        return encoded

    def digest(self) -> EncodingResult[str]:
        encoded = self.canonical_bytes()
        if isinstance(encoded, Err):
            return Err(_wrap("digest", encoded.failure))
        return Ok(sha256_hex(encoded.value))


def _fail(operation: str, condition: EncodingCondition) -> _Raised:
    return _Raised(EncodingFailure(operation, condition))


def _json_strings(value: JsonValue) -> list[str]:
    match value:
        case JsonString(text):
            return [text]
        case JsonArray(items):
            return [text for item in items for text in _json_strings(item)]
        case JsonObject(fields):
            return [text for key, child in fields for text in [key, *_json_strings(child)]]
        case _:
            return []


def _wire_strings(wire: CertificateWire) -> list[str]:
    texts = [wire.rule_revision, wire.source.identity, wire.source.revision]
    for name, projection in wire.digests.items():
        texts.append(name)
        texts.append(projection.digest)
        texts.append(projection.scope.name)
    for residual in wire.residuals:
        texts.extend(_json_strings(residual))
    for body in (wire.coordinate, wire.observations, wire.evidence):
        texts.extend(_json_strings(body))
    return texts


def _to_value(wire: CertificateWire) -> JsonValue:
    if any(_unpaired(text) for text in _wire_strings(wire)):
        raise _fail(_TO_VALUE, Parse("string contains an unpaired surrogate"))
    _require_normalized_residuals(wire.residuals, _TO_VALUE)
    return JsonObject(
        (
            (RULE_REVISION, JsonString(wire.rule_revision)),
            (SOURCE, _source_to_value(wire.source)),
            (COORDINATE, wire.coordinate),
            (DIGESTS, _digests_to_value(wire.digests)),
            (RESIDUALS, JsonArray(tuple(wire.residuals))),
            (OBSERVATIONS, wire.observations),
            (EVIDENCE, wire.evidence),
        )
    )


def _from_value(value: JsonValue) -> CertificateWire:
    _ensure_keys(
        value,
        "certificate",
        (RULE_REVISION, SOURCE, COORDINATE, DIGESTS, RESIDUALS, OBSERVATIONS, EVIDENCE),
    )
    digests = _digests_from_value(_field(value, DIGESTS))
    residuals = _array_field(value, RESIDUALS)
    _require_normalized_residuals(residuals, _FROM_VALUE)
    coordinate = _field(value, COORDINATE)
    observations = _field(value, OBSERVATIONS)
    evidence = _field(value, EVIDENCE)
    _require_canonical(coordinate, _FROM_VALUE)
    _require_canonical(observations, _FROM_VALUE)
    _require_canonical(evidence, _FROM_VALUE)
    rule_revision = _string_field(value, RULE_REVISION)
    source = _source_from_value(_field(value, SOURCE))
    return CertificateWire(rule_revision, source, coordinate, digests, residuals, observations, evidence)


def _require_normalized_residuals(residuals: Sequence[JsonValue], operation: str) -> None:
    normalized = normalize_residuals(residuals)
    if isinstance(normalized, Err):
        raise _Raised(_wrap(operation, normalized.failure))
    if normalized.value == tuple(residuals):
        return
    expected = canonical_bytes(JsonArray(normalized.value))
    if isinstance(expected, Err):
        raise _Raised(_wrap(operation, expected.failure))
    actual = canonical_bytes(JsonArray(tuple(residuals)))
    if isinstance(actual, Err):
        raise _Raised(_wrap(operation, actual.failure))
    raise _fail(operation, ResidualsNotNormalized(expected.value, actual.value))


def _require_canonical(value: JsonValue, operation: str) -> None:
    encoded = canonical_bytes(value)
    if isinstance(encoded, Err):
        raise _Raised(_wrap(operation, encoded.failure))


def _source_to_value(source: SourceRefWire) -> JsonValue:
    return JsonObject(
        ((IDENTITY, JsonString(source.identity)), (REVISION, JsonString(source.revision)))
    )


def _source_from_value(value: JsonValue) -> SourceRefWire:
    _ensure_keys(value, SOURCE, (IDENTITY, REVISION))
    return SourceRefWire(_string_field(value, IDENTITY), _string_field(value, REVISION))


def _digests_to_value(digests: dict[str, ProjectionDigestWire]) -> JsonValue:
    return JsonObject(
        tuple(
            (name, _digest_to_value(digests[name]))
            for name in sorted(digests, key=lambda name: name.encode("utf-8"))
        )
    )


def _digest_to_value(digest: ProjectionDigestWire) -> JsonValue:
    match digest.scope:
        case WithinRuntime(name):
            scope = JsonObject(((WITHIN_RUNTIME, JsonString(name)),))
        case CrossLanguage(name):
            scope = JsonObject(((CROSS_LANGUAGE, JsonString(name)),))
    return JsonObject(((DIGEST, JsonString(digest.digest)), (SCOPE, scope)))


def _digests_from_value(value: JsonValue) -> dict[str, ProjectionDigestWire]:
    if not isinstance(value, JsonObject):
        raise _shape_failure(value, DIGESTS, "object")
    _reject_duplicate_keys(value.fields, DIGESTS)
    return {name: _digest_from_value(digest) for name, digest in value.fields}


def _digest_from_value(value: JsonValue) -> ProjectionDigestWire:
    _ensure_keys(value, DIGEST, (DIGEST, SCOPE))
    digest = _string_field(value, DIGEST)
    return ProjectionDigestWire(digest, _scope_from_value(_field(value, SCOPE)))


def _scope_from_value(value: JsonValue) -> DigestScope:
    _ensure_keys(value, SCOPE, (WITHIN_RUNTIME, CROSS_LANGUAGE))
    if not isinstance(value, JsonObject):
        raise _shape_failure(value, SCOPE, "object")
    match value.fields:
        case ((key, JsonString(name)),) if key == WITHIN_RUNTIME:
            return WithinRuntime(name)
        case ((key, JsonString(name)),) if key == CROSS_LANGUAGE:
            return CrossLanguage(name)
        case _:
            raise _shape_failure(
                value, SCOPE, "object with one of within_runtime or cross_language"
            )


def _kind_name(value: JsonValue) -> str:
    match value:
        case JsonNull():
            return "null"
        case JsonBool():
            return "bool"
        case JsonNumber():
            return "number"
        case JsonString():
            return "string"
        case JsonArray():
            return "array"
        case JsonObject():
            return "object"


def _shape_failure(value: JsonValue, name: str, expected: str) -> _Raised:
    return _fail(_FROM_VALUE, UnexpectedShape(name, expected, _kind_name(value)))


def _reject_duplicate_keys(fields: tuple[tuple[str, JsonValue], ...], path: str) -> None:
    for index, (key, _) in enumerate(fields):
        if any(earlier == key for earlier, _ in fields[:index]):
            raise _fail(_FROM_VALUE, DuplicateKey(path, key))


def _ensure_keys(value: JsonValue, name: str, known: tuple[str, ...]) -> None:
    if not isinstance(value, JsonObject):
        raise _shape_failure(value, name, "object")
    fields = value.fields
    unknown = next((index for index, (key, _) in enumerate(fields) if key not in known), None)
    _reject_duplicate_keys(fields if unknown is None else fields[:unknown], name)
    if unknown is not None:
        raise _fail(_FROM_VALUE, UnknownField(fields[unknown][0]))


def _field(obj: JsonValue, name: str) -> JsonValue:
    if isinstance(obj, JsonObject):
        for key, child in obj.fields:
            if key == name:
                return child
    raise _fail(_FROM_VALUE, MissingField(name))


def _string_field(obj: JsonValue, name: str) -> str:
    value = _field(obj, name)
    if isinstance(value, JsonString):
        return value.value
    raise _shape_failure(value, name, "string")


def _array_field(obj: JsonValue, name: str) -> tuple[JsonValue, ...]:
    value = _field(obj, name)
    if isinstance(value, JsonArray):
        return value.items
    raise _shape_failure(value, name, "array")
