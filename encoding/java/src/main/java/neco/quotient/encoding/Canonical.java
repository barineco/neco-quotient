package neco.quotient.encoding;

import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.CharBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

final class Canonical {

    private static final String CANONICAL_BYTES = "canonical_bytes";
    private static final String DECODE_CANONICAL = "decode_canonical";
    private static final String NORMALIZE_RESIDUALS = "normalize_residuals";

    private Canonical() {
    }

    private static final class Abort extends RuntimeException {
        private static final long serialVersionUID = 1L;
        private final transient EncodingCondition condition;

        Abort(EncodingCondition condition) {
            super(null, null, false, false);
            this.condition = condition;
        }
    }

    private record Keyed(byte[] key, JsonValue.Field field) {
    }

    static Result<byte[], EncodingFailure> canonicalBytes(JsonValue value) {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try {
            write(value, "$", out);
        } catch (Abort abort) {
            return new Result.Rejected<>(EncodingFailure.of(CANONICAL_BYTES, abort.condition));
        }
        return new Result.Accepted<>(out.toByteArray());
    }

    static Result<JsonValue, EncodingFailure> decodeCanonical(byte[] bytes) {
        String text;
        try {
            text = StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(bytes))
                    .toString();
        } catch (CharacterCodingException error) {
            return parseFailure("input is not valid UTF-8");
        }
        JsonValue parsed;
        try {
            parsed = JsonParser.parse(text);
        } catch (JsonParser.ParseException error) {
            return parseFailure(error.getMessage());
        }
        byte[] expected;
        switch (canonicalBytes(parsed)) {
            case Result.Accepted<byte[], EncodingFailure> accepted -> expected = accepted.value();
            case Result.Rejected<byte[], EncodingFailure> rejected -> {
                return new Result.Rejected<>(EncodingFailure.wrap(DECODE_CANONICAL, rejected.error()));
            }
        }
        if (!Arrays.equals(expected, bytes)) {
            return new Result.Rejected<>(EncodingFailure.of(DECODE_CANONICAL,
                    new EncodingCondition.NotCanonical(expected, bytes.clone())));
        }
        return new Result.Accepted<>(parsed);
    }

    private static Result<JsonValue, EncodingFailure> parseFailure(String message) {
        return new Result.Rejected<>(
                EncodingFailure.of(DECODE_CANONICAL, new EncodingCondition.Parse(message)));
    }

    static Result<List<JsonValue>, EncodingFailure> normalizeResiduals(List<JsonValue> residuals) {
        record Entry(byte[] bytes, JsonValue value) {
        }
        List<Entry> keyed = new ArrayList<>();
        for (JsonValue residual : residuals) {
            JsonValue normalized;
            try {
                normalized = normalizeAt(residual, "$");
            } catch (Abort abort) {
                return new Result.Rejected<>(EncodingFailure.of(NORMALIZE_RESIDUALS, abort.condition));
            }
            switch (canonicalBytes(normalized)) {
                case Result.Accepted<byte[], EncodingFailure> accepted ->
                        keyed.add(new Entry(accepted.value(), normalized));
                case Result.Rejected<byte[], EncodingFailure> rejected -> {
                    return new Result.Rejected<>(EncodingFailure.wrap(NORMALIZE_RESIDUALS, rejected.error()));
                }
            }
        }
        keyed.sort((left, right) -> Arrays.compareUnsigned(left.bytes(), right.bytes()));
        List<JsonValue> out = new ArrayList<>();
        byte[] previous = null;
        for (Entry entry : keyed) {
            if (previous != null && Arrays.equals(previous, entry.bytes())) {
                continue;
            }
            previous = entry.bytes();
            out.add(entry.value());
        }
        return new Result.Accepted<>(List.copyOf(out));
    }

    private static JsonValue normalizeAt(JsonValue value, String path) {
        return switch (value) {
            case JsonValue.Null n -> n;
            case JsonValue.Bool b -> b;
            case JsonValue.Text t -> {
                utf8(t.value(), "string at " + path);
                yield t;
            }
            case JsonValue.Number n -> throw new Abort(new EncodingCondition.NumberNotCanonical(path));
            case JsonValue.Arr a -> {
                List<JsonValue> items = new ArrayList<>();
                for (int index = 0; index < a.items().size(); index++) {
                    items.add(normalizeAt(a.items().get(index), path + "[" + index + "]"));
                }
                yield new JsonValue.Arr(items);
            }
            case JsonValue.Obj o -> {
                List<JsonValue.Field> fields = new ArrayList<>();
                for (Keyed keyed : sortedFields(o.fields(), path)) {
                    String key = keyed.field().key();
                    fields.add(new JsonValue.Field(key, normalizeAt(keyed.field().value(), path + "." + key)));
                }
                yield new JsonValue.Obj(fields);
            }
        };
    }

    private static void write(JsonValue value, String path, ByteArrayOutputStream out) {
        switch (value) {
            case JsonValue.Null n -> out.writeBytes(ascii("null"));
            case JsonValue.Bool b -> out.writeBytes(ascii(b.value() ? "true" : "false"));
            case JsonValue.Number n -> throw new Abort(new EncodingCondition.NumberNotCanonical(path));
            case JsonValue.Text t -> writeString(t.value(), "string at " + path, out);
            case JsonValue.Arr a -> {
                out.write('[');
                for (int index = 0; index < a.items().size(); index++) {
                    if (index > 0) {
                        out.write(',');
                    }
                    write(a.items().get(index), path + "[" + index + "]", out);
                }
                out.write(']');
            }
            case JsonValue.Obj o -> {
                out.write('{');
                List<Keyed> sorted = sortedFields(o.fields(), path);
                for (int index = 0; index < sorted.size(); index++) {
                    if (index > 0) {
                        out.write(',');
                    }
                    String key = sorted.get(index).field().key();
                    writeString(key, "object key at " + path, out);
                    out.write(':');
                    write(sorted.get(index).field().value(), path + "." + key, out);
                }
                out.write('}');
            }
        }
    }

    private static List<Keyed> sortedFields(List<JsonValue.Field> fields, String path) {
        List<Keyed> sorted = new ArrayList<>();
        for (JsonValue.Field field : fields) {
            sorted.add(new Keyed(utf8(field.key(), "object key at " + path), field));
        }
        sorted.sort((left, right) -> Arrays.compareUnsigned(left.key(), right.key()));
        for (int index = 1; index < sorted.size(); index++) {
            if (Arrays.equals(sorted.get(index - 1).key(), sorted.get(index).key())) {
                throw new Abort(new EncodingCondition.DuplicateKey(path, sorted.get(index - 1).field().key()));
            }
        }
        return sorted;
    }

    private static void writeString(String text, String where, ByteArrayOutputStream out) {
        byte[] encoded = utf8(text, where);
        out.write('"');
        for (byte raw : encoded) {
            int unit = raw & 0xff;
            switch (unit) {
                case '"' -> out.writeBytes(ascii("\\\""));
                case '\\' -> out.writeBytes(ascii("\\\\"));
                case 0x08 -> out.writeBytes(ascii("\\b"));
                case 0x0c -> out.writeBytes(ascii("\\f"));
                case '\n' -> out.writeBytes(ascii("\\n"));
                case '\r' -> out.writeBytes(ascii("\\r"));
                case '\t' -> out.writeBytes(ascii("\\t"));
                default -> {
                    if (unit < 0x20) {
                        out.writeBytes(ascii(String.format("\\u%04x", unit)));
                    } else {
                        out.write(unit);
                    }
                }
            }
        }
        out.write('"');
    }

    static byte[] utf8(String text, String where) {
        try {
            ByteBuffer encoded = StandardCharsets.UTF_8.newEncoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .encode(CharBuffer.wrap(text));
            byte[] bytes = new byte[encoded.remaining()];
            encoded.get(bytes);
            return bytes;
        } catch (CharacterCodingException error) {
            throw new Abort(new EncodingCondition.Parse("unpaired surrogate in " + where));
        }
    }

    static boolean hasUnpairedSurrogate(String text) {
        try {
            utf8(text, "string");
            return false;
        } catch (Abort abort) {
            return true;
        }
    }

    private static byte[] ascii(String text) {
        return text.getBytes(StandardCharsets.US_ASCII);
    }
}
