import unittest

from neco_quotient_encoding import canonical_bytes, normalize_residuals

from _support import arr, obj, position_of, text, unwrap


class PermutationTest(unittest.TestCase):
    def test_object_key_insertion_order_does_not_change_canonical_bytes(self):
        forward = obj(("a", text("1")), ("b", text("2")), ("c", arr(text("x"), text("y"))))
        reversed_ = obj(("c", arr(text("x"), text("y"))), ("b", text("2")), ("a", text("1")))
        self.assertEqual(unwrap(canonical_bytes(forward)), unwrap(canonical_bytes(reversed_)))

    def test_nested_object_key_insertion_order_does_not_change_canonical_bytes(self):
        forward = obj(
            ("outer", obj(("p", text("1")), ("q", obj(("m", text("3")), ("n", text("4")))))),
        )
        reversed_ = obj(
            ("outer", obj(("q", obj(("n", text("4")), ("m", text("3")))), ("p", text("1")))),
        )
        changed = obj(
            ("outer", obj(("p", text("1")), ("q", obj(("m", text("3")), ("n", text("5")))))),
        )
        encoded = unwrap(canonical_bytes(forward))
        self.assertEqual(encoded, unwrap(canonical_bytes(reversed_)))
        self.assertNotEqual(encoded, unwrap(canonical_bytes(changed)))

    def test_non_ascii_keys_are_ordered_by_utf8_bytes(self):
        forward = obj(
            ("あ", text("1")),
            ("a", text("2")),
            ("é", text("3")),
            ("Z", text("4")),
            ("\U0001f600", text("5")),
            ("｡", text("6")),
        )
        reversed_ = obj(
            ("｡", text("6")),
            ("Z", text("4")),
            ("é", text("3")),
            ("\U0001f600", text("5")),
            ("a", text("2")),
            ("あ", text("1")),
        )
        encoded = unwrap(canonical_bytes(forward))
        self.assertEqual(encoded, unwrap(canonical_bytes(reversed_)))
        needles = ['"Z":', '"a":', '"é":', '"あ":', '"｡":', '"\U0001f600":']
        positions = [position_of(encoded, needle) for needle in needles]
        self.assertNotIn(None, positions)
        self.assertEqual(positions, sorted(positions))
        self.assertLess(position_of(encoded, '"｡":'), position_of(encoded, '"\U0001f600":'))

    def test_digest_name_insertion_order_does_not_change_canonical_bytes(self):
        def entry(fill):
            return obj(("digest", text(fill)), ("scope", obj(("cross_language", text("sha256")))))

        forward = obj(("～", entry("1")), ("\U0001f600", entry("2")), ("evidence", entry("3")))
        reversed_ = obj(("evidence", entry("3")), ("\U0001f600", entry("2")), ("～", entry("1")))
        encoded = unwrap(canonical_bytes(forward))
        self.assertEqual(encoded, unwrap(canonical_bytes(reversed_)))
        self.assertLess(position_of(encoded, '"～":'), position_of(encoded, '"\U0001f600":'))

    def test_normalize_residuals_is_idempotent(self):
        values = [
            obj(("y", text("2")), ("x", text("1"))),
            arr(text("z")),
            obj(("x", text("1")), ("y", text("2"))),
        ]
        once = unwrap(normalize_residuals(values))
        twice = unwrap(normalize_residuals(once))
        self.assertEqual(once, twice)

    def test_normalize_residuals_is_order_independent(self):
        first = obj(("x", text("1")), ("y", text("2")))
        permuted = obj(("y", text("2")), ("x", text("1")))
        second = obj(("k", text("v")))
        one = unwrap(normalize_residuals([first, second, permuted]))
        two = unwrap(normalize_residuals([second, permuted, first]))
        self.assertEqual(one, two)

    def test_normalize_residuals_removes_duplicates(self):
        first = obj(("x", text("1")), ("y", text("2")))
        permuted = obj(("y", text("2")), ("x", text("1")))
        second = arr(text("z"))
        normalized = unwrap(normalize_residuals([first, second, permuted]))
        self.assertEqual(len(normalized), 2)


if __name__ == "__main__":
    unittest.main()
