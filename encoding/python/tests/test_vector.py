import unittest

from neco_quotient_encoding import JsonString, canonical_bytes, sha256_hex

from _support import arr, text, unwrap

ESCAPE_TABLE = [
    ('"', '\\"'),
    ("\\", "\\\\"),
    ("\u0008", "\\b"),
    ("\u000c", "\\f"),
    ("\n", "\\n"),
    ("\r", "\\r"),
    ("\t", "\\t"),
    ("\u0000", "\\u0000"),
    ("\u001f", "\\u001f"),
    ("/", "/"),
    ("\u007f", "\u007f"),
    ("é", "é"),
    ("日", "日"),
    ("\U0001f600", "\U0001f600"),
]


class VectorTest(unittest.TestCase):
    def test_escape_table_matches_canonical_output(self):
        for source, output in ESCAPE_TABLE:
            with self.subTest(source=source):
                expected = f'"{output}"'.encode("utf-8")
                self.assertEqual(unwrap(canonical_bytes(JsonString(source))), expected)

    def test_control_character_is_written_as_lowercase_unicode_escape(self):
        self.assertEqual(unwrap(canonical_bytes(text("a\u001fb"))), b'"a\\u001fb"')

    def test_sha256_matches_fips_180_4_vectors(self):
        self.assertEqual(
            sha256_hex(b""),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
        )
        self.assertEqual(
            sha256_hex(b"abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
        )
        self.assertEqual(
            sha256_hex(b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
        )


if __name__ == "__main__":
    unittest.main()
