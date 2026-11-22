from neco_quotient_encoding import (
    CertificateWire,
    EncodingFailure,
    Err,
    JsonArray,
    JsonNull,
    JsonObject,
    JsonString,
    Ok,
    ProjectionDigestWire,
    SourceRefWire,
    WithinRuntime,
    condition_name,
)


def unwrap(result):
    assert isinstance(result, Ok), f"expected Ok, got {result!r}"
    return result.value


def failure_of(result):
    assert isinstance(result, Err), f"expected Err, got {result!r}"
    return result.failure


def name_of(result):
    return condition_name(failure_of(result))


def text(value):
    return JsonString(value)


def obj(*pairs):
    return JsonObject(tuple(pairs))


def arr(*items):
    return JsonArray(tuple(items))


def digest(fill):
    return ProjectionDigestWire(fill * 64, WithinRuntime("rust"))


def certificate(residuals=(), coordinate=None, digests=None):
    return CertificateWire(
        rule_revision="r",
        source=SourceRefWire("s", "v"),
        coordinate=JsonNull() if coordinate is None else coordinate,
        digests={} if digests is None else digests,
        residuals=tuple(residuals),
        observations=JsonNull(),
        evidence=JsonNull(),
    )


def digest_value(fill):
    return obj(
        ("digest", text(fill * 64)),
        ("scope", obj(("within_runtime", text("rust")))),
    )


def set_field(value, key, replacement):
    return JsonObject(
        tuple((name, replacement if name == key else child) for name, child in value.fields)
    )


def position_of(haystack, needle):
    index = haystack.find(needle.encode("utf-8"))
    return None if index < 0 else index
