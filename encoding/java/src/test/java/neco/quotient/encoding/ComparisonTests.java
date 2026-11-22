package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.check;
import static neco.quotient.encoding.Suite.same;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

final class ComparisonTests {

    static final int EXPECTED_CASES = 2196;

    private ComparisonTests() {
    }

    static Path corpusDir() {
        return Path.of("..", "..", "comparison", "canonical-encoding");
    }

    static List<JsonValue> rows(String name) throws IOException {
        String text = Files.readString(corpusDir().resolve(name), StandardCharsets.UTF_8);
        return ((JsonValue.Arr) JsonParser.parse(text)).items();
    }

    private static JsonValue field(JsonValue object, String key) {
        for (JsonValue.Field field : ((JsonValue.Obj) object).fields()) {
            if (field.key().equals(key)) {
                return field.value();
            }
        }
        throw new AssertionError("missing field " + key);
    }

    private static String string(JsonValue value) {
        return ((JsonValue.Text) value).value();
    }

    private static List<JsonValue> items(JsonValue value) {
        return ((JsonValue.Arr) value).items();
    }

    private static JsonValue str(String value) {
        return new JsonValue.Text(value);
    }

    private static JsonValue object(Object... pairs) {
        return Suite.obj(pairs);
    }

    private static String hexOf(byte[] bytes) {
        StringBuilder out = new StringBuilder();
        for (byte b : bytes) {
            out.append(String.format("%02x", b & 0xff));
        }
        return out.toString();
    }

    private static byte[] bytesOfHex(String hex) {
        check(hex.length() % 2 == 0, "odd hex length");
        byte[] out = new byte[hex.length() / 2];
        for (int i = 0; i < out.length; i++) {
            out[i] = (byte) Integer.parseInt(hex.substring(2 * i, 2 * i + 2), 16);
        }
        return out;
    }

    static JsonValue treeToJson(JsonValue tree) {
        return switch (string(field(tree, "t"))) {
            case "null" -> new JsonValue.Null();
            case "true" -> new JsonValue.Bool(true);
            case "false" -> new JsonValue.Bool(false);
            case "string" -> str(string(field(tree, "v")));
            case "number" -> new JsonValue.Number(string(field(tree, "v")));
            case "array" -> {
                List<JsonValue> out = new ArrayList<>();
                for (JsonValue item : items(field(tree, "v"))) {
                    out.add(treeToJson(item));
                }
                yield new JsonValue.Arr(out);
            }
            case "object" -> {
                List<JsonValue.Field> out = new ArrayList<>();
                for (JsonValue pair : items(field(tree, "v"))) {
                    out.add(new JsonValue.Field(string(items(pair).get(0)), treeToJson(items(pair).get(1))));
                }
                yield new JsonValue.Obj(out);
            }
            default -> throw new AssertionError("unknown tree kind");
        };
    }

    private static JsonValue tagged(String kind, JsonValue value) {
        return value == null ? object("t", str(kind)) : object("t", str(kind), "v", value);
    }

    static JsonValue jsonToTree(JsonValue value) {
        return switch (value) {
            case JsonValue.Null n -> tagged("null", null);
            case JsonValue.Bool b -> tagged(b.value() ? "true" : "false", null);
            case JsonValue.Number n -> tagged("number", str(n.notation()));
            case JsonValue.Text t -> tagged("string", str(t.value()));
            case JsonValue.Arr a -> {
                List<JsonValue> out = new ArrayList<>();
                for (JsonValue item : a.items()) {
                    out.add(jsonToTree(item));
                }
                yield tagged("array", new JsonValue.Arr(out));
            }
            case JsonValue.Obj o -> {
                List<JsonValue> out = new ArrayList<>();
                for (JsonValue.Field field : o.fields()) {
                    out.add(new JsonValue.Arr(List.of(str(field.key()), jsonToTree(field.value()))));
                }
                yield tagged("object", new JsonValue.Arr(out));
            }
        };
    }

    private static JsonValue strings(Object... pairs) {
        return Suite.obj(pairs);
    }

    private static JsonValue fieldsJson(EncodingCondition condition) {
        return switch (condition) {
            case EncodingCondition.NumberNotCanonical c -> strings("path", str(c.path()));
            case EncodingCondition.DuplicateKey c -> strings("path", str(c.path()), "key", str(c.key()));
            case EncodingCondition.NotCanonical c ->
                    strings("expected", str(hexOf(c.expected())), "actual", str(hexOf(c.actual())));
            case EncodingCondition.Parse c -> new JsonValue.Obj(List.of());
            case EncodingCondition.MissingField c -> strings("field", str(c.field()));
            case EncodingCondition.UnknownField c -> strings("field", str(c.field()));
            case EncodingCondition.UnexpectedShape c ->
                    strings("field", str(c.field()), "expected", str(c.expected()), "actual", str(c.actual()));
            case EncodingCondition.ResidualsNotNormalized c ->
                    strings("expected", str(hexOf(c.expected())), "actual", str(hexOf(c.actual())));
            case EncodingCondition.MessageTooLong c ->
                    strings("length", str(Long.toString(c.length())), "maximum", str(Long.toUnsignedString(c.maximum())));
        };
    }

    static JsonValue failureJson(EncodingFailure failure) {
        List<JsonValue> inner = new ArrayList<>();
        for (EncodingFailure contributing : failure.contributing()) {
            inner.add(failureJson(contributing));
        }
        return object("operation", str(failure.operation()), "condition", str(failure.conditionName()),
                "fields", fieldsJson(failure.condition()), "contributing", new JsonValue.Arr(inner));
    }

    private static Result<JsonValue, EncodingFailure> certificateOk(Result<CertificateWire, EncodingFailure> built) {
        return switch (built) {
            case Result.Rejected<CertificateWire, EncodingFailure> rejected -> new Result.Rejected<>(rejected.error());
            case Result.Accepted<CertificateWire, EncodingFailure> accepted -> certificateOk(accepted.value());
        };
    }

    private static Result<JsonValue, EncodingFailure> certificateOk(CertificateWire wire) {
        JsonValue value;
        byte[] bytes;
        String digest;
        switch (wire.toValue()) {
            case Result.Accepted<JsonValue, EncodingFailure> a -> value = a.value();
            case Result.Rejected<JsonValue, EncodingFailure> r -> {
                return new Result.Rejected<>(r.error());
            }
        }
        switch (wire.canonicalBytes()) {
            case Result.Accepted<byte[], EncodingFailure> a -> bytes = a.value();
            case Result.Rejected<byte[], EncodingFailure> r -> {
                return new Result.Rejected<>(r.error());
            }
        }
        switch (wire.digest()) {
            case Result.Accepted<String, EncodingFailure> a -> digest = a.value();
            case Result.Rejected<String, EncodingFailure> r -> {
                return new Result.Rejected<>(r.error());
            }
        }
        return new Result.Accepted<>(object("value", jsonToTree(value), "bytes", str(hexOf(bytes)),
                "digest", str(digest)));
    }

    private static DigestScope scopeOf(JsonValue pair) {
        String name = string(items(pair).get(1));
        return switch (string(items(pair).get(0))) {
            case "within_runtime" -> new DigestScope.WithinRuntime(name);
            case "cross_language" -> new DigestScope.CrossLanguage(name);
            default -> throw new AssertionError("unknown scope kind");
        };
    }

    private static CertificateWire wireOf(JsonValue input) {
        JsonValue source = field(input, "source");
        Map<String, ProjectionDigestWire> digests = new HashMap<>();
        for (JsonValue entry : items(field(input, "digests"))) {
            JsonValue body = items(entry).get(1);
            digests.put(string(items(entry).get(0)),
                    new ProjectionDigestWire(string(field(body, "digest")), scopeOf(field(body, "scope"))));
        }
        List<JsonValue> residuals = new ArrayList<>();
        for (JsonValue residual : items(field(input, "residuals"))) {
            residuals.add(treeToJson(residual));
        }
        return new CertificateWire(string(field(input, "rule_revision")),
                new SourceRefWire(string(field(source, "identity")), string(field(source, "revision"))),
                treeToJson(field(input, "coordinate")), digests, residuals,
                treeToJson(field(input, "observations")), treeToJson(field(input, "evidence")));
    }

    private static Result<JsonValue, EncodingFailure> run(String op, JsonValue input) {
        switch (op) {
            case "canonical_bytes":
                return map(Encoding.canonicalBytes(treeToJson(input)), bytes -> object("bytes", str(hexOf(bytes))));
            case "decode_canonical":
                return map(Encoding.decodeCanonical(bytesOfHex(string(field(input, "bytes")))),
                        value -> object("value", jsonToTree(value)));
            case "normalize_residuals": {
                List<JsonValue> residuals = new ArrayList<>();
                for (JsonValue residual : items(field(input, "residuals"))) {
                    residuals.add(treeToJson(residual));
                }
                return map(Encoding.normalizeResiduals(residuals), values -> {
                    List<JsonValue> trees = new ArrayList<>();
                    for (JsonValue value : values) {
                        trees.add(jsonToTree(value));
                    }
                    return object("values", new JsonValue.Arr(trees));
                });
            }
            case "sha256_hex":
                return map(Encoding.sha256Hex(bytesOfHex(string(field(input, "bytes")))),
                        hex -> object("hex", str(hex)));
            case "certificate_from_value":
                return certificateOk(CertificateWire.fromValue(treeToJson(input)));
            case "certificate_to_value":
                return certificateOk(wireOf(input));
            default:
                throw new AssertionError("unknown operation " + op);
        }
    }

    private static <A> Result<JsonValue, EncodingFailure> map(Result<A, EncodingFailure> result,
            java.util.function.Function<A, JsonValue> convert) {
        return switch (result) {
            case Result.Accepted<A, EncodingFailure> accepted -> new Result.Accepted<>(convert.apply(accepted.value()));
            case Result.Rejected<A, EncodingFailure> rejected -> new Result.Rejected<>(rejected.error());
        };
    }

    static JsonValue outcome(JsonValue testCase) {
        JsonValue name = str(string(field(testCase, "name")));
        return switch (run(string(field(testCase, "op")), field(testCase, "input"))) {
            case Result.Accepted<JsonValue, EncodingFailure> accepted -> object("name", name, "ok", accepted.value());
            case Result.Rejected<JsonValue, EncodingFailure> rejected ->
                    object("name", name, "failure", failureJson(rejected.error()));
        };
    }

    static boolean sameTree(JsonValue left, JsonValue right) {
        if (left instanceof JsonValue.Obj a && right instanceof JsonValue.Obj b) {
            if (a.fields().size() != b.fields().size()) {
                return false;
            }
            for (JsonValue.Field field : a.fields()) {
                JsonValue other = null;
                for (JsonValue.Field candidate : b.fields()) {
                    if (candidate.key().equals(field.key())) {
                        other = candidate.value();
                    }
                }
                if (other == null || !sameTree(field.value(), other)) {
                    return false;
                }
            }
            return true;
        }
        if (left instanceof JsonValue.Arr a && right instanceof JsonValue.Arr b) {
            if (a.items().size() != b.items().size()) {
                return false;
            }
            for (int i = 0; i < a.items().size(); i++) {
                if (!sameTree(a.items().get(i), b.items().get(i))) {
                    return false;
                }
            }
            return true;
        }
        return left.equals(right);
    }

    static void register(Suite suite) {
        suite.add("comparisonOutcomesEqualRustOutcomes", () -> {
            List<JsonValue> cases = rows("cases.json");
            List<JsonValue> expected = rows("rust-outcomes.json");
            same(EXPECTED_CASES, cases.size(), "number of cases");
            same(EXPECTED_CASES, expected.size(), "number of expected outcomes");
            List<String> differing = new ArrayList<>();
            for (int i = 0; i < cases.size(); i++) {
                String name = string(field(cases.get(i), "name"));
                same(name, string(field(expected.get(i), "name")), "name at " + i);
                JsonValue actual;
                try {
                    actual = outcome(cases.get(i));
                } catch (RuntimeException error) {
                    differing.add(name);
                    continue;
                }
                if (!sameTree(expected.get(i), actual)) {
                    differing.add(name);
                }
            }
            System.out.println("compared " + cases.size() + " cases, " + differing.size() + " differ");
            for (String name : differing.subList(0, Math.min(10, differing.size()))) {
                System.out.println("  differs: " + name);
            }
            same(0, differing.size(), "number of differing cases");
        });
        suite.add("caseNamesAreUniqueAndEveryConditionAppears", () -> {
            Set<String> names = new HashSet<>();
            Set<String> conditions = new HashSet<>();
            for (JsonValue outcome : rows("rust-outcomes.json")) {
                check(names.add(string(field(outcome, "name"))), "duplicate name");
                collect(outcome, conditions);
            }
            same(8, conditions.size(), "conditions in the expectations");
        });
    }

    private static void collect(JsonValue outcome, Set<String> conditions) {
        if (outcome instanceof JsonValue.Obj object) {
            for (JsonValue.Field field : object.fields()) {
                if (field.key().equals("failure")) {
                    collectFailure(field.value(), conditions);
                }
            }
        }
    }

    private static void collectFailure(JsonValue failure, Set<String> conditions) {
        conditions.add(string(field(failure, "condition")));
        for (JsonValue inner : items(field(failure, "contributing"))) {
            collectFailure(inner, conditions);
        }
    }
}
