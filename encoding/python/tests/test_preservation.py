import unittest

from neco_quotient_encoding import (
    CertificateWire,
    CrossLanguage,
    JsonObject,
    ProjectionDigestWire,
    canonical_bytes,
    decode_canonical,
    normalize_residuals,
)

from _support import arr, certificate, digest, obj, set_field, text, unwrap


class PreservationTest(unittest.TestCase):
    def test_decode_then_encode_preserves_bytes(self):
        data = b'{"a":["x",null,true],"b":{"c":"d"}}'
        decoded = unwrap(decode_canonical(data))
        self.assertEqual(unwrap(canonical_bytes(decoded)), data)

    def test_digest_names_are_read_from_object_keys_in_any_input_order(self):
        def entry(fill):
            return obj(
                ("digest", text(fill * 64)),
                ("scope", obj(("within_runtime", text("rust")))),
            )

        forward = obj(("p1", entry("a")), ("p2", entry("b")), ("p3", entry("c")))
        reversed_ = obj(("p3", entry("c")), ("p2", entry("b")), ("p1", entry("a")))
        base = unwrap(certificate().to_value())
        one = set_field(base, "digests", forward)
        two = set_field(base, "digests", reversed_)
        first = unwrap(CertificateWire.from_value(one))
        second = unwrap(CertificateWire.from_value(two))
        self.assertEqual(first, second)
        self.assertEqual(unwrap(first.canonical_bytes()), unwrap(second.canonical_bytes()))
        self.assertEqual(unwrap(first.digest()), unwrap(second.digest()))

    def test_projection_digest_map_insertion_order_does_not_change_digest(self):
        one = certificate()
        one.digests["p1"] = digest("a")
        one.digests["p3"] = digest("c")
        one.digests["p2"] = digest("b")
        two = certificate()
        two.digests["p3"] = digest("c")
        two.digests["p2"] = digest("b")
        two.digests["p1"] = digest("a")
        self.assertEqual(unwrap(one.canonical_bytes()), unwrap(two.canonical_bytes()))
        self.assertEqual(unwrap(one.digest()), unwrap(two.digest()))

    def test_residual_order_does_not_change_digest(self):
        first = obj(("x", text("1")), ("y", text("2")))
        permuted = obj(("y", text("2")), ("x", text("1")))
        second = arr(text("z"))
        one = certificate(unwrap(normalize_residuals([first, second, permuted])))
        two = certificate(unwrap(normalize_residuals([second, permuted, first])))
        self.assertEqual(unwrap(one.canonical_bytes()), unwrap(two.canonical_bytes()))
        self.assertEqual(unwrap(one.digest()), unwrap(two.digest()))

    def test_digest_object_bytes_are_canonical_without_renormalization(self):
        wire = certificate()
        wire.digests["p2"] = digest("b")
        wire.digests["p1"] = digest("a")
        encoded = unwrap(wire.canonical_bytes())
        decoded = unwrap(decode_canonical(encoded))
        self.assertEqual(unwrap(canonical_bytes(decoded)), encoded)

    def test_scope_difference_for_same_name_changes_wire_bytes(self):
        cross = ProjectionDigestWire("a" * 64, CrossLanguage("scheme-1"))
        one = certificate()
        one.digests["p1"] = digest("a")
        two = certificate()
        two.digests["p1"] = cross
        self.assertNotEqual(unwrap(one.canonical_bytes()), unwrap(two.canonical_bytes()))

    def test_digest_value_change_changes_wire_bytes(self):
        one = certificate()
        one.digests["p2"] = digest("b")
        two = certificate()
        two.digests["p2"] = digest("d")
        self.assertNotEqual(unwrap(one.canonical_bytes()), unwrap(two.canonical_bytes()))


if __name__ == "__main__":
    unittest.main()
