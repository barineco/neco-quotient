package neco.quotient.encoding;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.List;

public final class Encoding {

    private Encoding() {
    }

    public static Result<byte[], EncodingFailure> canonicalBytes(JsonValue value) {
        return Canonical.canonicalBytes(value);
    }

    public static Result<JsonValue, EncodingFailure> decodeCanonical(byte[] bytes) {
        return Canonical.decodeCanonical(bytes);
    }

    public static Result<List<JsonValue>, EncodingFailure> normalizeResiduals(List<JsonValue> values) {
        return Canonical.normalizeResiduals(values);
    }

    public static Result<String, EncodingFailure> sha256Hex(byte[] bytes) {
        MessageDigest digest;
        try {
            digest = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException error) {
            throw new IllegalStateException("SHA-256 is required of every Java platform", error);
        }
        StringBuilder out = new StringBuilder(64);
        for (byte b : digest.digest(bytes)) {
            out.append(String.format("%02x", b & 0xff));
        }
        return new Result.Accepted<>(out.toString());
    }
}
