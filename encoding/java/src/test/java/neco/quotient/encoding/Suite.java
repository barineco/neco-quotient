package neco.quotient.encoding;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

final class Suite {

    interface Body {
        void run() throws Exception;
    }

    private final Map<String, Body> tests = new LinkedHashMap<>();

    void add(String name, Body body) {
        if (tests.put(name, body) != null) {
            throw new IllegalStateException("duplicate test name " + name);
        }
    }

    int run() {
        int failed = 0;
        for (Map.Entry<String, Body> test : tests.entrySet()) {
            try {
                test.getValue().run();
                System.out.println("ok   " + test.getKey());
            } catch (Throwable error) {
                failed++;
                System.out.println("FAIL " + test.getKey() + ": " + error.getMessage());
            }
        }
        System.out.println((tests.size() - failed) + " passed, " + failed + " failed");
        return failed;
    }

    static void check(boolean condition, String message) {
        if (!condition) {
            throw new AssertionError(message);
        }
    }

    static void same(Object expected, Object actual, String message) {
        if (!expected.equals(actual)) {
            throw new AssertionError(message + ": expected " + expected + " but was " + actual);
        }
    }

    static void sameBytes(byte[] expected, byte[] actual, String message) {
        if (!Arrays.equals(expected, actual)) {
            throw new AssertionError(message + ": expected " + new String(expected, StandardCharsets.ISO_8859_1)
                    + " but was " + new String(actual, StandardCharsets.ISO_8859_1));
        }
    }

    static <V> V ok(Result<V, EncodingFailure> result) {
        return switch (result) {
            case Result.Accepted<V, EncodingFailure> accepted -> accepted.value();
            case Result.Rejected<V, EncodingFailure> rejected ->
                    throw new AssertionError("unexpected failure " + rejected.error());
        };
    }

    static <V> EncodingFailure failure(Result<V, EncodingFailure> result) {
        return switch (result) {
            case Result.Accepted<V, EncodingFailure> accepted ->
                    throw new AssertionError("unexpected success " + accepted.value());
            case Result.Rejected<V, EncodingFailure> rejected -> rejected.error();
        };
    }

    static JsonValue text(String value) {
        return new JsonValue.Text(value);
    }

    static JsonValue obj(Object... pairs) {
        java.util.ArrayList<JsonValue.Field> fields = new java.util.ArrayList<>();
        for (int i = 0; i < pairs.length; i += 2) {
            fields.add(new JsonValue.Field((String) pairs[i], (JsonValue) pairs[i + 1]));
        }
        return new JsonValue.Obj(fields);
    }

    static JsonValue arr(JsonValue... items) {
        return new JsonValue.Arr(List.of(items));
    }

    static JsonValue nul() {
        return new JsonValue.Null();
    }

    static JsonValue number(String notation) {
        return new JsonValue.Number(notation);
    }

    static byte[] utf8(String text) {
        return text.getBytes(StandardCharsets.UTF_8);
    }

    static String str(byte[] bytes) {
        return new String(bytes, StandardCharsets.UTF_8);
    }

    static int position(byte[] haystack, String needle) {
        byte[] target = utf8(needle);
        for (int i = 0; i + target.length <= haystack.length; i++) {
            if (Arrays.equals(Arrays.copyOfRange(haystack, i, i + target.length), target)) {
                return i;
            }
        }
        return -1;
    }

    static CertificateWire certificate(List<JsonValue> residuals) {
        return new CertificateWire("r", new SourceRefWire("s", "v"), nul(), Map.of(), residuals, nul(), nul());
    }

    static ProjectionDigestWire digest(char fill) {
        return new ProjectionDigestWire(String.valueOf(fill).repeat(64), new DigestScope.WithinRuntime("rust"));
    }

    static JsonValue setField(JsonValue value, String key, JsonValue replacement) {
        JsonValue.Obj object = (JsonValue.Obj) value;
        java.util.ArrayList<JsonValue.Field> fields = new java.util.ArrayList<>();
        for (JsonValue.Field field : object.fields()) {
            fields.add(field.key().equals(key) ? new JsonValue.Field(key, replacement) : field);
        }
        return new JsonValue.Obj(fields);
    }

    static JsonValue push(JsonValue value, String key, JsonValue added) {
        JsonValue.Obj object = (JsonValue.Obj) value;
        java.util.ArrayList<JsonValue.Field> fields = new java.util.ArrayList<>(object.fields());
        fields.add(new JsonValue.Field(key, added));
        return new JsonValue.Obj(fields);
    }
}
