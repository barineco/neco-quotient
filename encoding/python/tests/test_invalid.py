import unittest

from neco_quotient_encoding import (
    CertificateWire,
    DuplicateKey,
    JsonNull,
    JsonNumber,
    JsonObject,
    JsonArray,
    MissingField,
    NumberNotCanonical,
    ResidualsNotNormalized,
    UnexpectedShape,
    UnknownField,
    canonical_bytes,
    condition_name,
    decode_canonical,
    normalize_residuals,
)

from _support import (
    arr,
    certificate,
    digest_value,
    failure_of,
    name_of,
    obj,
    set_field,
    text,
    unwrap,
)


def valid_value():
    return unwrap(certificate().to_value())


def with_extra(value, key, child):
    return JsonObject(value.fields + ((key, child),))


class InvalidTest(unittest.TestCase):
    def test_number_in_decoded_bytes_is_rejected(self):
        self.assertEqual(name_of(decode_canonical(b'{"n":1}')), "number_not_canonical")

    def test_non_canonical_escape_is_rejected(self):
        self.assertEqual(name_of(decode_canonical(b'{"a":"\\u0041"}')), "not_canonical")

    def test_duplicate_key_is_rejected_by_decode(self):
        self.assertEqual(name_of(decode_canonical(b'{"a":"x","a":"y"}')), "duplicate_key")

    def test_whitespace_is_not_canonical(self):
        self.assertEqual(name_of(decode_canonical(b'{ "a":"b"}')), "not_canonical")

    def test_unsorted_keys_are_not_canonical(self):
        self.assertEqual(name_of(decode_canonical(b'{"b":"x","a":"y"}')), "not_canonical")

    def test_missing_field_is_reported(self):
        value = obj(
            ("rule_revision", text("r")),
            ("source", obj(("identity", text("s")), ("revision", text("v")))),
            ("coordinate", JsonNull()),
            ("digests", obj()),
            ("residuals", arr()),
            ("evidence", JsonNull()),
        )
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertEqual(failure.condition, MissingField("observations"))

    def test_unknown_field_is_rejected_by_from_value(self):
        value = with_extra(valid_value(), "extra", JsonNull())
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.condition, UnknownField("extra"))

    def test_unexpected_shape_reports_observed_kind(self):
        value = set_field(valid_value(), "rule_revision", JsonNumber("1"))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertIsInstance(failure.condition, UnexpectedShape)
        self.assertEqual(failure.condition.actual, "number")

    def test_non_normal_residuals_are_rejected_by_to_value(self):
        unsorted = [obj(("b", text("2"))), obj(("a", text("1")))]
        self.assertEqual(name_of(certificate(unsorted).to_value()), "residuals_not_normalized")

    def test_duplicate_key_certificate_is_rejected_by_from_value(self):
        value = with_extra(valid_value(), "rule_revision", text("other"))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertIsInstance(failure.condition, DuplicateKey)
        self.assertEqual(failure.condition.key, "rule_revision")

    def test_non_normal_residuals_are_rejected_by_from_value(self):
        value = set_field(
            valid_value(), "residuals", arr(obj(("b", text("2"))), obj(("a", text("1"))))
        )
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertIsInstance(failure.condition, ResidualsNotNormalized)

    def test_number_in_coordinate_is_rejected_by_from_value(self):
        value = set_field(valid_value(), "coordinate", obj(("n", JsonNumber("2.5"))))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertIsInstance(failure.condition, NumberNotCanonical)

    def test_digests_as_array_are_rejected_by_from_value(self):
        entry = obj(
            ("digest", text("a" * 64)),
            ("projection", text("p1")),
            ("scope", obj(("within_runtime", text("rust")))),
        )
        value = set_field(valid_value(), "digests", arr(entry))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertEqual(failure.condition, UnexpectedShape("digests", "object", "array"))

    def test_duplicate_digest_name_is_rejected_before_map_conversion(self):
        value = set_field(
            valid_value(),
            "digests",
            obj(("p1", digest_value("a")), ("p1", digest_value("b"))),
        )
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertEqual(failure.condition, DuplicateKey("digests", "p1"))

    def test_projection_field_inside_a_digest_entry_is_rejected(self):
        entry = with_extra(digest_value("a"), "projection", text("p1"))
        value = set_field(valid_value(), "digests", obj(("p1", entry)))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.condition, UnknownField("projection"))

    def test_digest_entry_without_scope_is_reported_as_missing(self):
        entry = obj(("digest", text("a" * 64)))
        value = set_field(valid_value(), "digests", obj(("p1", entry)))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.condition, MissingField("scope"))

    def test_digest_scope_with_two_kinds_is_rejected(self):
        scope = obj(("within_runtime", text("rust")), ("cross_language", text("sha256")))
        entry = obj(("digest", text("a" * 64)), ("scope", scope))
        value = set_field(valid_value(), "digests", obj(("p1", entry)))
        failure = failure_of(CertificateWire.from_value(value))
        self.assertIsInstance(failure.condition, UnexpectedShape)
        self.assertEqual(failure.condition.field, "scope")

    def assert_number_rejected_by_from_value(self, value):
        failure = failure_of(CertificateWire.from_value(value))
        self.assertEqual(failure.operation, "from_value")
        self.assertTrue(failure.contributing)
        self.assertIsInstance(failure.contributing[0].condition, NumberNotCanonical)

    def test_number_in_observations_is_rejected_by_from_value(self):
        value = set_field(valid_value(), "observations", obj(("n", JsonNumber("2.5"))))
        self.assert_number_rejected_by_from_value(value)

    def test_number_in_evidence_is_rejected_by_from_value(self):
        value = set_field(valid_value(), "evidence", arr(JsonNumber("1")))
        self.assert_number_rejected_by_from_value(value)

    def test_number_in_residual_is_rejected_by_from_value(self):
        value = set_field(valid_value(), "residuals", arr(obj(("n", JsonNumber("1")))))
        self.assert_number_rejected_by_from_value(value)

    def test_number_in_coordinate_fails_canonical_bytes_and_digest(self):
        wire = certificate(coordinate=obj(("n", JsonNumber("2.5"))))
        failure = failure_of(wire.canonical_bytes())
        self.assertEqual(failure.operation, "canonical_bytes")
        self.assertTrue(failure.contributing)
        failure = failure_of(wire.digest())
        self.assertEqual(failure.operation, "digest")

    def test_number_is_rejected(self):
        self.assertEqual(name_of(canonical_bytes(JsonNumber("1"))), "number_not_canonical")
        nested = obj(("n", JsonNumber("2.5")))
        self.assertEqual(name_of(canonical_bytes(nested)), "number_not_canonical")
        failure = failure_of(canonical_bytes(JsonArray((JsonNull(), nested))))
        self.assertEqual(failure.condition, NumberNotCanonical("$[1].n"))

    def test_duplicate_key_is_rejected(self):
        value = obj(("a", text("x")), ("a", text("y")))
        failure = failure_of(canonical_bytes(value))
        self.assertEqual(failure.condition, DuplicateKey("$", "a"))

    def test_normalize_residuals_rejects_numbers_and_duplicate_keys(self):
        number = failure_of(normalize_residuals([obj(("n", JsonNumber("1")))]))
        self.assertEqual(number.operation, "normalize_residuals")
        self.assertEqual(condition_name(number), "number_not_canonical")
        duplicate = failure_of(normalize_residuals([obj(("a", text("1")), ("a", text("2")))]))
        self.assertEqual(condition_name(duplicate), "duplicate_key")

    def test_parser_rejects_inputs_outside_json(self):
        rejected = [
            b"",
            b"\xff",
            b"\xef\xbb\xbfnull",
            b'"\\ud83d"',
            b'"\\ude00"',
            b"01",
            b"1.",
            b"+1",
            b"NaN",
            b"Infinity",
            b"nullx",
            b"[1,]",
            b'{"a":1,}',
            b'"a\nb"',
            b"[" * 129 + b"]" * 129,
        ]
        for data in rejected:
            with self.subTest(data=data):
                self.assertEqual(name_of(decode_canonical(data)), "parse_failed")

    def test_parser_accepts_surrogate_pair_and_reports_not_canonical(self):
        self.assertEqual(name_of(decode_canonical(b'"\\ud83d\\ude00"')), "not_canonical")
        nested = b"[" * 128 + b"]" * 128
        self.assertEqual(unwrap(canonical_bytes(unwrap(decode_canonical(nested)))), nested)


if __name__ == "__main__":
    unittest.main()
