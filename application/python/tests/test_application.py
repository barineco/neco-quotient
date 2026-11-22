import unittest

from neco_quotient_application import (
    DuplicateKey,
    KeyedBlocks,
    Residual,
    Value,
    apply,
    keyed_blocks_of,
)


class ApplicationTests(unittest.TestCase):
    def test_present_key_returns_its_value(self):
        built = keyed_blocks_of([("a", 0), ("b", 1), ("c", 2)])
        assert isinstance(built, KeyedBlocks)
        self.assertEqual(apply(built, "b"), Value(1))

    def test_absent_key_returns_residual_with_the_key(self):
        built = keyed_blocks_of([("a", 0)])
        assert isinstance(built, KeyedBlocks)
        self.assertEqual(apply(built, "z"), Residual("z"))

    def test_entries_keep_construction_order(self):
        built = keyed_blocks_of([("c", 0), ("a", 1), ("b", 2)])
        assert isinstance(built, KeyedBlocks)
        self.assertEqual(built.entries(), (("c", 0), ("a", 1), ("b", 2)))

    def test_first_duplicate_in_scan_order_is_reported(self):
        built = keyed_blocks_of([("a", 0), ("b", 1), ("b", 2), ("a", 3)])
        self.assertEqual(built, DuplicateKey("b"))

    def test_empty_table_returns_residual(self):
        built = keyed_blocks_of([])
        assert isinstance(built, KeyedBlocks)
        self.assertEqual(apply(built, ""), Residual(""))


if __name__ == "__main__":
    unittest.main()
