from collections.abc import Sequence

from .failure import (
    DuplicateKey,
    EncodingFailure,
    EncodingResult,
    Err,
    NotCanonical,
    NumberNotCanonical,
    Ok,
    Parse,
    _Raised,
    _RaisedCondition,
    _wrap,
)
from .parser import ParseError, parse
from .value import (
    JsonArray,
    JsonBool,
    JsonNull,
    JsonNumber,
    JsonObject,
    JsonString,
    JsonValue,
)

_ESCAPES = {
    '"': '\\"',
    "\\": "\\\\",
    "\b": "\\b",
    "\f": "\\f",
    "\n": "\\n",
    "\r": "\\r",
    "\t": "\\t",
}


def canonical_bytes(value: JsonValue) -> EncodingResult[bytes]:
    try:
        return Ok(_canonical(value))
    except _RaisedCondition as raised:
        return Err(EncodingFailure("canonical_bytes", raised.condition))


def decode_canonical(data: bytes) -> EncodingResult[JsonValue]:
    try:
        parsed = parse(data)
    except ParseError as error:
        return Err(EncodingFailure("decode_canonical", Parse(str(error))))
    encoded = canonical_bytes(parsed)
    if isinstance(encoded, Err):
        return Err(_wrap("decode_canonical", encoded.failure))
    if encoded.value != data:
        return Err(
            EncodingFailure("decode_canonical", NotCanonical(encoded.value, bytes(data)))
        )
    return Ok(parsed)


def _canonical(value: JsonValue) -> bytes:
    _require_text(value)
    out = bytearray()
    _write(value, "$", out)
    return bytes(out)


def _normalize_value(value: JsonValue) -> JsonValue:
    _require_text(value)
    return _normalize_at(value, "$")


def _unpaired(text: str) -> bool:
    try:
        text.encode("utf-8")
    except UnicodeEncodeError:
        return True
    return False


def _require_text(value: JsonValue) -> None:
    match value:
        case JsonString(text):
            if _unpaired(text):
                raise _RaisedCondition(Parse("string contains an unpaired surrogate"))
        case JsonArray(items):
            for item in items:
                _require_text(item)
        case JsonObject(fields):
            for key, child in fields:
                if _unpaired(key):
                    raise _RaisedCondition(Parse("key contains an unpaired surrogate"))
                _require_text(child)
        case _:
            pass


def _normalize_at(value: JsonValue, path: str) -> JsonValue:
    match value:
        case JsonNull() | JsonBool() | JsonString():
            return value
        case JsonNumber():
            raise _RaisedCondition(NumberNotCanonical(path))
        case JsonArray(items):
            return JsonArray(
                tuple(_normalize_at(item, f"{path}[{index}]") for index, item in enumerate(items))
            )
        case JsonObject(fields):
            return JsonObject(
                tuple(
                    (key, _normalize_at(child, f"{path}.{key}"))
                    for key, child in _sorted_fields(fields, path)
                )
            )


def _write(value: JsonValue, path: str, out: bytearray) -> None:
    match value:
        case JsonNull():
            out += b"null"
        case JsonBool(flag):
            out += b"true" if flag else b"false"
        case JsonNumber():
            raise _RaisedCondition(NumberNotCanonical(path))
        case JsonString(text):
            _write_string(text, out)
        case JsonArray(items):
            out += b"["
            for index, item in enumerate(items):
                if index > 0:
                    out += b","
                _write(item, f"{path}[{index}]", out)
            out += b"]"
        case JsonObject(fields):
            out += b"{"
            for index, (key, child) in enumerate(_sorted_fields(fields, path)):
                if index > 0:
                    out += b","
                _write_string(key, out)
                out += b":"
                _write(child, f"{path}.{key}", out)
            out += b"}"


def _sorted_fields(
    fields: tuple[tuple[str, JsonValue], ...], path: str
) -> list[tuple[str, JsonValue]]:
    keyed = sorted(((key.encode("utf-8"), key, child) for key, child in fields), key=lambda entry: entry[0])
    for index in range(1, len(keyed)):
        if keyed[index - 1][0] == keyed[index][0]:
            raise _RaisedCondition(DuplicateKey(path, keyed[index - 1][1]))
    return [(key, child) for _, key, child in keyed]


def _write_string(text: str, out: bytearray) -> None:
    pieces: list[str] = ['"']
    for character in text:
        escaped = _ESCAPES.get(character)
        if escaped is not None:
            pieces.append(escaped)
        elif ord(character) < 0x20:
            pieces.append(f"\\u{ord(character):04x}")
        else:
            pieces.append(character)
    pieces.append('"')
    out += "".join(pieces).encode("utf-8")


def _canonical_of(value: JsonValue) -> bytes:
    result = canonical_bytes(value)
    if isinstance(result, Err):
        raise _Raised(result.failure)
    return result.value


def normalize_residuals(values: Sequence[JsonValue]) -> EncodingResult[tuple[JsonValue, ...]]:
    keyed: list[tuple[bytes, JsonValue]] = []
    try:
        for residual in values:
            normalized = _normalize_value(residual)
            keyed.append((_canonical_of(normalized), normalized))
    except _RaisedCondition as raised:
        return Err(EncodingFailure("normalize_residuals", raised.condition))
    except _Raised as raised:
        return Err(_wrap("normalize_residuals", raised.failure))
    keyed.sort(key=lambda entry: entry[0])
    kept: list[tuple[bytes, JsonValue]] = []
    for entry in keyed:
        if not kept or kept[-1][0] != entry[0]:
            kept.append(entry)
    return Ok(tuple(value for _, value in kept))
