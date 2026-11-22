import unittest

from neco_quotient_encoding import (
    CertificateWire,
    CrossLanguage,
    JsonString,
    ProjectionDigestWire,
    canonical_bytes,
    condition_name,
    normalize_residuals,
)

from _support import arr, certificate, failure_of, name_of, obj, text, unwrap

LONE = "a\ud800b"
LONE_LOW = "\udc00"


class UnpairedSurrogateTest(unittest.TestCase):
    def test_lone_surrogates_cannot_be_encoded_as_utf8(self):
        with self.assertRaises(UnicodeEncodeError):
            LONE.encode("utf-8")

    def test_canonical_bytes_rejects_string_value(self):
        failure = failure_of(canonical_bytes(text(LONE)))
        self.assertEqual(failure.operation, "canonical_bytes")
        self.assertEqual(condition_name(failure), "parse_failed")

    def test_canonical_bytes_rejects_key(self):
        value = arr(obj((LONE_LOW, text("v"))))
        self.assertEqual(name_of(canonical_bytes(value)), "parse_failed")

    def test_normalize_residuals_rejects_string_and_key(self):
        failure = failure_of(normalize_residuals([text(LONE)]))
        self.assertEqual(failure.operation, "normalize_residuals")
        self.assertEqual(condition_name(failure), "parse_failed")
        self.assertEqual(name_of(normalize_residuals([obj((LONE, text("v")))])), "parse_failed")

    def test_to_value_rejects_each_string_position(self):
        sound = certificate()
        variants = []
        for field_name, replacement in (
            ("rule_revision", LONE),
            ("coordinate", obj((LONE, text("v")))),
            ("observations", text(LONE)),
            ("evidence", arr(text(LONE))),
        ):
            wire = certificate()
            setattr(wire, field_name, replacement)
            variants.append(wire)
        wire = certificate()
        wire.source = type(sound.source)(LONE, "v")
        variants.append(wire)
        wire = certificate()
        wire.digests[LONE] = ProjectionDigestWire("a" * 64, CrossLanguage("x"))
        variants.append(wire)
        wire = certificate()
        wire.digests["p"] = ProjectionDigestWire(LONE, CrossLanguage("x"))
        variants.append(wire)
        wire = certificate()
        wire.digests["p"] = ProjectionDigestWire("a" * 64, CrossLanguage(LONE))
        variants.append(wire)
        wire = certificate(residuals=[text(LONE)])
        variants.append(wire)
        for wire in variants:
            failure = failure_of(wire.to_value())
            self.assertEqual(condition_name(failure), "parse_failed")
            self.assertEqual(failure_of(wire.canonical_bytes()).operation, "canonical_bytes")

    def test_paired_surrogates_written_as_one_character_are_accepted(self):
        value = JsonString("\U0001f600")
        self.assertEqual(unwrap(canonical_bytes(value)), '"\U0001f600"'.encode("utf-8"))


if __name__ == "__main__":
    unittest.main()
