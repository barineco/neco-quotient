package neco.quotient.encoding;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

final class WireCodec {

    private static final String RULE_REVISION = "rule_revision";
    private static final String SOURCE = "source";
    private static final String IDENTITY = "identity";
    private static final String REVISION = "revision";
    private static final String COORDINATE = "coordinate";
    private static final String DIGESTS = "digests";
    private static final String DIGEST = "digest";
    private static final String SCOPE = "scope";
    private static final String WITHIN_RUNTIME = "within_runtime";
    private static final String CROSS_LANGUAGE = "cross_language";
    private static final String RESIDUALS = "residuals";
    private static final String OBSERVATIONS = "observations";
    private static final String EVIDENCE = "evidence";

    private static final String FROM_VALUE = "from_value";
    private static final String TO_VALUE = "to_value";
    private static final String CANONICAL_BYTES = "canonical_bytes";
    private static final String DIGEST_OPERATION = "digest";

    private WireCodec() {
    }

    private static final class Failed extends RuntimeException {
        private static final long serialVersionUID = 1L;
        private final transient EncodingFailure failure;

        Failed(EncodingFailure failure) {
            super(null, null, false, false);
            this.failure = failure;
        }
    }

    private static <V> V require(Result<V, EncodingFailure> result, String operation) {
        return switch (result) {
            case Result.Accepted<V, EncodingFailure> accepted -> accepted.value();
            case Result.Rejected<V, EncodingFailure> rejected ->
                    throw new Failed(EncodingFailure.wrap(operation, rejected.error()));
        };
    }

    static int compareUtf8(String left, String right) {
        int i = 0;
        int j = 0;
        while (i < left.length() && j < right.length()) {
            int a = left.codePointAt(i);
            int b = right.codePointAt(j);
            if (a != b) {
                return Integer.compare(a, b);
            }
            i += Character.charCount(a);
            j += Character.charCount(b);
        }
        return Boolean.compare(i < left.length(), j < right.length());
    }

    static Result<JsonValue, EncodingFailure> toValue(CertificateWire wire) {
        try {
            requireNormalizedResiduals(wire.residuals(), TO_VALUE);
            JsonValue value = new JsonValue.Obj(List.of(
                    new JsonValue.Field(RULE_REVISION, new JsonValue.Text(wire.ruleRevision())),
                    new JsonValue.Field(SOURCE, sourceToValue(wire.source())),
                    new JsonValue.Field(COORDINATE, wire.coordinate()),
                    new JsonValue.Field(DIGESTS, digestsToValue(wire.digests())),
                    new JsonValue.Field(RESIDUALS, new JsonValue.Arr(wire.residuals())),
                    new JsonValue.Field(OBSERVATIONS, wire.observations()),
                    new JsonValue.Field(EVIDENCE, wire.evidence())));
            rejectUnpairedSurrogates(value, "$");
            return new Result.Accepted<>(value);
        } catch (Failed failed) {
            return new Result.Rejected<>(failed.failure);
        }
    }

    static Result<CertificateWire, EncodingFailure> fromValue(JsonValue value) {
        try {
            ensureKeys(value, "certificate", List.of(RULE_REVISION, SOURCE, COORDINATE, DIGESTS, RESIDUALS,
                    OBSERVATIONS, EVIDENCE));
            Map<String, ProjectionDigestWire> digests = digestsFromValue(field(value, DIGESTS));
            List<JsonValue> residuals = arrayField(value, RESIDUALS);
            requireNormalizedResiduals(residuals, FROM_VALUE);
            JsonValue coordinate = field(value, COORDINATE);
            JsonValue observations = field(value, OBSERVATIONS);
            JsonValue evidence = field(value, EVIDENCE);
            requireCanonical(coordinate, FROM_VALUE);
            requireCanonical(observations, FROM_VALUE);
            requireCanonical(evidence, FROM_VALUE);
            String ruleRevision = stringField(value, RULE_REVISION);
            SourceRefWire source = sourceFromValue(field(value, SOURCE));
            return new Result.Accepted<>(
                    new CertificateWire(ruleRevision, source, coordinate, digests, residuals, observations,
                            evidence));
        } catch (Failed failed) {
            return new Result.Rejected<>(failed.failure);
        }
    }

    static Result<byte[], EncodingFailure> canonicalBytes(CertificateWire wire) {
        try {
            JsonValue value = require(toValue(wire), CANONICAL_BYTES);
            return new Result.Accepted<>(require(Canonical.canonicalBytes(value), CANONICAL_BYTES));
        } catch (Failed failed) {
            return new Result.Rejected<>(failed.failure);
        }
    }

    static Result<String, EncodingFailure> digest(CertificateWire wire) {
        try {
            byte[] bytes = require(canonicalBytes(wire), DIGEST_OPERATION);
            return new Result.Accepted<>(require(Encoding.sha256Hex(bytes), DIGEST_OPERATION));
        } catch (Failed failed) {
            return new Result.Rejected<>(failed.failure);
        }
    }

    private static void rejectUnpairedSurrogates(JsonValue value, String path) {
        switch (value) {
            case JsonValue.Null n -> { }
            case JsonValue.Bool b -> { }
            case JsonValue.Number n -> { }
            case JsonValue.Text t -> checkText(t.value(), "string at " + path);
            case JsonValue.Arr a -> {
                for (int index = 0; index < a.items().size(); index++) {
                    rejectUnpairedSurrogates(a.items().get(index), path + "[" + index + "]");
                }
            }
            case JsonValue.Obj o -> {
                for (JsonValue.Field field : o.fields()) {
                    checkText(field.key(), "object key at " + path);
                    rejectUnpairedSurrogates(field.value(), path + "." + field.key());
                }
            }
        }
    }

    private static void checkText(String text, String where) {
        if (Canonical.hasUnpairedSurrogate(text)) {
            throw new Failed(EncodingFailure.of(TO_VALUE,
                    new EncodingCondition.Parse("unpaired surrogate in " + where)));
        }
    }

    private static void requireNormalizedResiduals(List<JsonValue> residuals, String operation) {
        List<JsonValue> normalized = require(Canonical.normalizeResiduals(residuals), operation);
        if (normalized.equals(residuals)) {
            return;
        }
        byte[] expected = require(Canonical.canonicalBytes(new JsonValue.Arr(normalized)), operation);
        byte[] actual = require(Canonical.canonicalBytes(new JsonValue.Arr(residuals)), operation);
        throw new Failed(EncodingFailure.of(operation, new EncodingCondition.ResidualsNotNormalized(expected, actual)));
    }

    private static void requireCanonical(JsonValue value, String operation) {
        require(Canonical.canonicalBytes(value), operation);
    }

    private static JsonValue sourceToValue(SourceRefWire source) {
        return new JsonValue.Obj(List.of(
                new JsonValue.Field(IDENTITY, new JsonValue.Text(source.identity())),
                new JsonValue.Field(REVISION, new JsonValue.Text(source.revision()))));
    }

    private static SourceRefWire sourceFromValue(JsonValue value) {
        ensureKeys(value, SOURCE, List.of(IDENTITY, REVISION));
        String identity = stringField(value, IDENTITY);
        String revision = stringField(value, REVISION);
        return new SourceRefWire(identity, revision);
    }

    private static JsonValue digestsToValue(Map<String, ProjectionDigestWire> digests) {
        List<JsonValue.Field> fields = new ArrayList<>();
        for (Map.Entry<String, ProjectionDigestWire> entry : digests.entrySet()) {
            fields.add(new JsonValue.Field(entry.getKey(), digestToValue(entry.getValue())));
        }
        return new JsonValue.Obj(fields);
    }

    private static JsonValue digestToValue(ProjectionDigestWire digest) {
        JsonValue scope = switch (digest.scope()) {
            case DigestScope.WithinRuntime within -> new JsonValue.Obj(
                    List.of(new JsonValue.Field(WITHIN_RUNTIME, new JsonValue.Text(within.name()))));
            case DigestScope.CrossLanguage cross -> new JsonValue.Obj(
                    List.of(new JsonValue.Field(CROSS_LANGUAGE, new JsonValue.Text(cross.name()))));
        };
        return new JsonValue.Obj(List.of(
                new JsonValue.Field(DIGEST, new JsonValue.Text(digest.digest())),
                new JsonValue.Field(SCOPE, scope)));
    }

    private static Map<String, ProjectionDigestWire> digestsFromValue(JsonValue value) {
        List<JsonValue.Field> fields = asObject(value, DIGESTS);
        rejectDuplicateKeys(fields, DIGESTS);
        Map<String, ProjectionDigestWire> out = new TreeMap<>(WireCodec::compareUtf8);
        for (JsonValue.Field entry : fields) {
            out.put(entry.key(), digestFromValue(entry.value()));
        }
        return out;
    }

    private static ProjectionDigestWire digestFromValue(JsonValue value) {
        ensureKeys(value, DIGEST, List.of(DIGEST, SCOPE));
        String digest = stringField(value, DIGEST);
        DigestScope scope = scopeFromValue(field(value, SCOPE));
        return new ProjectionDigestWire(digest, scope);
    }

    private static DigestScope scopeFromValue(JsonValue value) {
        ensureKeys(value, SCOPE, List.of(WITHIN_RUNTIME, CROSS_LANGUAGE));
        List<JsonValue.Field> fields = asObject(value, SCOPE);
        if (fields.size() == 1 && fields.get(0).value() instanceof JsonValue.Text name) {
            String key = fields.get(0).key();
            if (key.equals(WITHIN_RUNTIME)) {
                return new DigestScope.WithinRuntime(name.value());
            }
            if (key.equals(CROSS_LANGUAGE)) {
                return new DigestScope.CrossLanguage(name.value());
            }
        }
        throw shapeFailure(value, SCOPE, "object with one of within_runtime or cross_language");
    }

    private static String kindName(JsonValue value) {
        return switch (value) {
            case JsonValue.Null n -> "null";
            case JsonValue.Bool b -> "bool";
            case JsonValue.Number n -> "number";
            case JsonValue.Text t -> "string";
            case JsonValue.Arr a -> "array";
            case JsonValue.Obj o -> "object";
        };
    }

    private static Failed shapeFailure(JsonValue value, String field, String expected) {
        return new Failed(EncodingFailure.of(FROM_VALUE,
                new EncodingCondition.UnexpectedShape(field, expected, kindName(value))));
    }

    private static List<JsonValue.Field> asObject(JsonValue value, String name) {
        if (value instanceof JsonValue.Obj object) {
            return object.fields();
        }
        throw shapeFailure(value, name, "object");
    }

    private static void rejectDuplicateKeys(List<JsonValue.Field> fields, String path) {
        for (int index = 0; index < fields.size(); index++) {
            String key = fields.get(index).key();
            for (int earlier = 0; earlier < index; earlier++) {
                if (fields.get(earlier).key().equals(key)) {
                    throw new Failed(EncodingFailure.of(FROM_VALUE, new EncodingCondition.DuplicateKey(path, key)));
                }
            }
        }
    }

    private static void ensureKeys(JsonValue value, String name, List<String> known) {
        List<JsonValue.Field> fields = asObject(value, name);
        int unknown = -1;
        for (int index = 0; index < fields.size(); index++) {
            if (!known.contains(fields.get(index).key())) {
                unknown = index;
                break;
            }
        }
        rejectDuplicateKeys(fields.subList(0, unknown < 0 ? fields.size() : unknown), name);
        if (unknown >= 0) {
            throw new Failed(EncodingFailure.of(FROM_VALUE,
                    new EncodingCondition.UnknownField(fields.get(unknown).key())));
        }
    }

    private static JsonValue field(JsonValue object, String name) {
        if (object instanceof JsonValue.Obj fields) {
            for (JsonValue.Field field : fields.fields()) {
                if (field.key().equals(name)) {
                    return field.value();
                }
            }
        }
        throw new Failed(EncodingFailure.of(FROM_VALUE, new EncodingCondition.MissingField(name)));
    }

    private static String stringField(JsonValue object, String name) {
        JsonValue value = field(object, name);
        if (value instanceof JsonValue.Text text) {
            return text.value();
        }
        throw shapeFailure(value, name, "string");
    }

    private static List<JsonValue> arrayField(JsonValue object, String name) {
        JsonValue value = field(object, name);
        if (value instanceof JsonValue.Arr array) {
            return array.items();
        }
        throw shapeFailure(value, name, "array");
    }
}
