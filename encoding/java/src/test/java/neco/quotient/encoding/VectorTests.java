package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.ok;
import static neco.quotient.encoding.Suite.same;
import static neco.quotient.encoding.Suite.sameBytes;
import static neco.quotient.encoding.Suite.text;
import static neco.quotient.encoding.Suite.utf8;

final class VectorTests {

    private VectorTests() {
    }

    static void register(Suite suite) {
        suite.add("escapeTableMatchesCanonicalOutput", () -> {
            String[][] table = {
                {"\"", "\\\""},
                {"\\", "\\\\"},
                {"\b", "\\b"},
                {"\f", "\\f"},
                {"\n", "\\n"},
                {"\r", "\\r"},
                {"\t", "\\t"},
                {"\u0000", "\\u0000"},
                {"\u001f", "\\u001f"},
                {"/", "/"},
                {"\u007f", "\u007f"},
                {"é", "é"},
                {"日", "日"},
                {"😀", "😀"},
            };
            for (String[] row : table) {
                sameBytes(utf8("\"" + row[1] + "\""), ok(Encoding.canonicalBytes(text(row[0]))),
                        "input " + row[0].codePointAt(0));
            }
        });
        suite.add("controlCharacterIsWrittenAsLowercaseUnicodeEscape", () ->
                sameBytes(utf8("\"a\\u001fb\""), ok(Encoding.canonicalBytes(text("a\u001fb"))), "bytes"));
        suite.add("sha256MatchesFips1804Vectors", () -> {
            same("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
                    ok(Encoding.sha256Hex(utf8(""))), "empty");
            same("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
                    ok(Encoding.sha256Hex(utf8("abc"))), "abc");
            same("248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
                    ok(Encoding.sha256Hex(utf8("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"))),
                    "two blocks");
        });
    }
}
