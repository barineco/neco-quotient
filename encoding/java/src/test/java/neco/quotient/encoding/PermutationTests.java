package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.arr;
import static neco.quotient.encoding.Suite.check;
import static neco.quotient.encoding.Suite.obj;
import static neco.quotient.encoding.Suite.ok;
import static neco.quotient.encoding.Suite.position;
import static neco.quotient.encoding.Suite.sameBytes;
import static neco.quotient.encoding.Suite.text;

import java.util.Arrays;

final class PermutationTests {

    private PermutationTests() {
    }

    static void register(Suite suite) {
        suite.add("objectKeyInsertionOrderDoesNotChangeCanonicalBytes", () -> {
            JsonValue forward = obj("a", text("1"), "b", text("2"), "c", arr(text("x"), text("y")));
            JsonValue reversed = obj("c", arr(text("x"), text("y")), "b", text("2"), "a", text("1"));
            sameBytes(ok(Encoding.canonicalBytes(forward)), ok(Encoding.canonicalBytes(reversed)), "bytes");
        });
        suite.add("nestedObjectKeyInsertionOrderDoesNotChangeCanonicalBytes", () -> {
            JsonValue forward = obj("outer", obj("p", text("1"), "q", obj("m", text("3"), "n", text("4"))));
            JsonValue reversed = obj("outer", obj("q", obj("n", text("4"), "m", text("3")), "p", text("1")));
            JsonValue changed = obj("outer", obj("p", text("1"), "q", obj("m", text("3"), "n", text("5"))));
            byte[] encoded = ok(Encoding.canonicalBytes(forward));
            sameBytes(encoded, ok(Encoding.canonicalBytes(reversed)), "reversed");
            check(!Arrays.equals(encoded, ok(Encoding.canonicalBytes(changed))), "changed value must differ");
        });
        suite.add("nonAsciiKeysAreOrderedByUtf8Bytes", () -> {
            JsonValue forward = obj("あ", text("1"), "a", text("2"), "é", text("3"), "Z", text("4"),
                    "😀", text("5"), "｡", text("6"));
            JsonValue reversed = obj("｡", text("6"), "Z", text("4"), "é", text("3"),
                    "😀", text("5"), "a", text("2"), "あ", text("1"));
            byte[] encoded = ok(Encoding.canonicalBytes(forward));
            sameBytes(encoded, ok(Encoding.canonicalBytes(reversed)), "reversed");
            String[] needles = {"\"Z\":", "\"a\":", "\"é\":", "\"あ\":", "\"｡\":",
                    "\"😀\":"};
            int previous = -1;
            for (String needle : needles) {
                int at = position(encoded, needle);
                check(at >= 0, "missing " + needle);
                check(previous < at, "order of " + needle);
                previous = at;
            }
            check(position(encoded, "\"｡\":") < position(encoded, "\"😀\":"), "halfwidth before emoji");
        });
        suite.add("digestNameInsertionOrderDoesNotChangeCanonicalBytes", () -> {
            java.util.function.Function<String, JsonValue> entry =
                    fill -> obj("digest", text(fill), "scope", obj("cross_language", text("sha256")));
            JsonValue forward = obj("～", entry.apply("1"), "😀", entry.apply("2"),
                    "evidence", entry.apply("3"));
            JsonValue reversed = obj("evidence", entry.apply("3"), "😀", entry.apply("2"),
                    "～", entry.apply("1"));
            byte[] encoded = ok(Encoding.canonicalBytes(forward));
            sameBytes(encoded, ok(Encoding.canonicalBytes(reversed)), "reversed");
            check(position(encoded, "\"～\":") < position(encoded, "\"😀\":"),
                    "fullwidth tilde before emoji");
        });
    }
}
