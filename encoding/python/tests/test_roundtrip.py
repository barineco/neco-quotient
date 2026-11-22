import unittest

from neco_quotient_encoding import (
    CertificateWire,
    CrossLanguage,
    JsonArray,
    JsonBool,
    JsonNull,
    JsonString,
    ProjectionDigestWire,
    SourceRefWire,
    WithinRuntime,
    canonical_bytes,
    decode_canonical,
)

from _support import arr, obj, text, unwrap


def sample():
    return CertificateWire(
        rule_revision="rule-r1",
        source=SourceRefWire("source-a", "rev-1"),
        coordinate=obj(("axis", text("a")), ("zone", arr(JsonNull(), JsonBool(True)))),
        digests={
            "graph": ProjectionDigestWire("0" * 64, WithinRuntime("rust")),
            "metadata": ProjectionDigestWire("f" * 64, CrossLanguage("scheme-1")),
        },
        residuals=(obj(("a", text("1")), ("b", text("2"))),),
        observations=obj(("count", text("2")), ("unit", text("m"))),
        evidence=arr(obj(("id", text("e1")), ("kind", text("k")))),
    )


class RoundtripTest(unittest.TestCase):
    def test_certificate_survives_value_and_bytes_roundtrip(self):
        original = sample()
        encoded = unwrap(canonical_bytes(unwrap(original.to_value())))
        decoded = unwrap(decode_canonical(encoded))
        restored = unwrap(CertificateWire.from_value(decoded))
        self.assertEqual(restored, original)

    def test_unsorted_coordinate_keys_survive_bytes_roundtrip(self):
        original = sample()
        original.coordinate = obj(("zeta", text("z")), ("alpha", text("a")))
        encoded = unwrap(original.canonical_bytes())
        decoded = unwrap(decode_canonical(encoded))
        restored = unwrap(CertificateWire.from_value(decoded))
        self.assertEqual(unwrap(restored.canonical_bytes()), encoded)

    def test_digest_map_survives_roundtrip_with_each_scope_kind(self):
        original = sample()
        encoded = unwrap(original.canonical_bytes())
        restored = unwrap(CertificateWire.from_value(unwrap(decode_canonical(encoded))))
        self.assertEqual(len(restored.digests), 2)
        self.assertEqual(restored.digests["metadata"], original.digests["metadata"])
        self.assertEqual(restored.digests["graph"], original.digests["graph"])

    def test_absent_projection_name_is_not_invented_by_roundtrip(self):
        original = sample()
        del original.digests["metadata"]
        encoded = unwrap(original.canonical_bytes())
        restored = unwrap(CertificateWire.from_value(unwrap(decode_canonical(encoded))))
        self.assertEqual(len(restored.digests), 1)
        self.assertNotIn("metadata", restored.digests)


if __name__ == "__main__":
    unittest.main()
