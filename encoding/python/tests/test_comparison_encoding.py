import json
import unittest
from pathlib import Path

from neco_quotient_encoding import (
    CertificateWire,
    CrossLanguage,
    DuplicateKey,
    EncodingFailure,
    Err,
    JsonArray,
    JsonBool,
    JsonNull,
    JsonNumber,
    JsonObject,
    JsonString,
    MessageTooLong,
    MissingField,
    NotCanonical,
    NumberNotCanonical,
    Parse,
    ProjectionDigestWire,
    ResidualsNotNormalized,
    SourceRefWire,
    UnexpectedShape,
    UnknownField,
    WithinRuntime,
    canonical_bytes,
    condition_name,
    decode_canonical,
    normalize_residuals,
    sha256_hex,
)

COMPARISON_DIR = Path(__file__).resolve().parents[3] / "comparison" / "canonical-encoding"
EXPECTED_CASES = 2196


def tree_to_json(tree):
    kind = tree["t"]
    if kind == "null":
        return JsonNull()
    if kind == "true":
        return JsonBool(True)
    if kind == "false":
        return JsonBool(False)
    if kind == "string":
        return JsonString(tree["v"])
    if kind == "number":
        return JsonNumber(tree["v"])
    if kind == "array":
        return JsonArray(tuple(tree_to_json(item) for item in tree["v"]))
    assert kind == "object"
    return JsonObject(tuple((key, tree_to_json(child)) for key, child in tree["v"]))


def json_to_tree(value):
    if isinstance(value, JsonNull):
        return {"t": "null"}
    if isinstance(value, JsonBool):
        return {"t": "true" if value.value else "false"}
    if isinstance(value, JsonNumber):
        return {"t": "number", "v": value.notation}
    if isinstance(value, JsonString):
        return {"t": "string", "v": value.value}
    if isinstance(value, JsonArray):
        return {"t": "array", "v": [json_to_tree(item) for item in value.items]}
    assert isinstance(value, JsonObject)
    return {"t": "object", "v": [[key, json_to_tree(child)] for key, child in value.fields]}


def fields_json(condition):
    if isinstance(condition, NumberNotCanonical):
        return {"path": condition.path}
    if isinstance(condition, DuplicateKey):
        return {"path": condition.path, "key": condition.key}
    if isinstance(condition, NotCanonical):
        return {"expected": condition.expected.hex(), "actual": condition.actual.hex()}
    if isinstance(condition, Parse):
        return {}
    if isinstance(condition, MissingField):
        return {"field": condition.field}
    if isinstance(condition, UnknownField):
        return {"field": condition.field}
    if isinstance(condition, UnexpectedShape):
        return {
            "field": condition.field,
            "expected": condition.expected,
            "actual": condition.actual,
        }
    if isinstance(condition, ResidualsNotNormalized):
        return {"expected": condition.expected.hex(), "actual": condition.actual.hex()}
    assert isinstance(condition, MessageTooLong)
    return {"length": str(condition.length), "maximum": str(condition.maximum)}


def failure_json(failure: EncodingFailure):
    return {
        "operation": failure.operation,
        "condition": condition_name(failure),
        "fields": fields_json(failure.condition),
        "contributing": [failure_json(inner) for inner in failure.contributing],
    }


def scope_of(pair):
    kind, name = pair
    if kind == "within_runtime":
        return WithinRuntime(name)
    assert kind == "cross_language"
    return CrossLanguage(name)


def wire_of(value):
    digests = {}
    for name, body in value["digests"]:
        digests[name] = ProjectionDigestWire(body["digest"], scope_of(body["scope"]))
    return CertificateWire(
        rule_revision=value["rule_revision"],
        source=SourceRefWire(value["source"]["identity"], value["source"]["revision"]),
        coordinate=tree_to_json(value["coordinate"]),
        digests=digests,
        residuals=tuple(tree_to_json(item) for item in value["residuals"]),
        observations=tree_to_json(value["observations"]),
        evidence=tree_to_json(value["evidence"]),
    )


def certificate_outcome(wire):
    value = wire.to_value()
    if isinstance(value, Err):
        return {"failure": failure_json(value.failure)}
    encoded = wire.canonical_bytes()
    if isinstance(encoded, Err):
        return {"failure": failure_json(encoded.failure)}
    digest = wire.digest()
    if isinstance(digest, Err):
        return {"failure": failure_json(digest.failure)}
    return {
        "ok": {
            "value": json_to_tree(value.value),
            "bytes": encoded.value.hex(),
            "digest": digest.value,
        }
    }


def outcome_of(op, value):
    if op == "certificate_from_value":
        parsed = CertificateWire.from_value(tree_to_json(value))
        if isinstance(parsed, Err):
            return {"failure": failure_json(parsed.failure)}
        return certificate_outcome(parsed.value)
    if op == "certificate_to_value":
        return certificate_outcome(wire_of(value))
    if op == "canonical_bytes":
        result = canonical_bytes(tree_to_json(value))
        shape = lambda ok: {"bytes": ok.hex()}
    elif op == "decode_canonical":
        result = decode_canonical(bytes.fromhex(value["bytes"]))
        shape = lambda ok: {"value": json_to_tree(ok)}
    elif op == "normalize_residuals":
        result = normalize_residuals([tree_to_json(item) for item in value["residuals"]])
        shape = lambda ok: {"values": [json_to_tree(item) for item in ok]}
    else:
        assert op == "sha256_hex"
        return {"ok": {"hex": sha256_hex(bytes.fromhex(value["bytes"]))}}
    if isinstance(result, Err):
        return {"failure": failure_json(result.failure)}
    return {"ok": shape(result.value)}


class ComparisonEncodingTest(unittest.TestCase):
    def test_every_case_matches_rust_outcome(self):
        cases = json.loads((COMPARISON_DIR / "cases.json").read_bytes())
        expected = json.loads((COMPARISON_DIR / "rust-outcomes.json").read_bytes())
        self.assertEqual(len(cases), EXPECTED_CASES)
        self.assertEqual(len(expected), EXPECTED_CASES)
        by_name = {entry["name"]: entry for entry in expected}
        self.assertEqual(len(by_name), EXPECTED_CASES)
        differing = []
        compared = 0
        for case in cases:
            reference = by_name[case["name"]]
            actual = {"name": case["name"], **outcome_of(case["op"], case["input"])}
            compared += 1
            if actual != reference:
                differing.append(case["name"])
        print(f"compared {compared} cases, {len(differing)} differ")
        for name in differing[:10]:
            print(f"  differs: {name}")
        self.assertEqual(compared, EXPECTED_CASES)
        self.assertEqual(len(differing), 0)


if __name__ == "__main__":
    unittest.main()
