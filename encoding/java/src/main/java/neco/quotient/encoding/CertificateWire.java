package neco.quotient.encoding;

import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.TreeMap;

public record CertificateWire(
        String ruleRevision,
        SourceRefWire source,
        JsonValue coordinate,
        Map<String, ProjectionDigestWire> digests,
        List<JsonValue> residuals,
        JsonValue observations,
        JsonValue evidence) {

    public CertificateWire {
        Objects.requireNonNull(ruleRevision, "ruleRevision");
        Objects.requireNonNull(source, "source");
        Objects.requireNonNull(coordinate, "coordinate");
        Objects.requireNonNull(digests, "digests");
        Objects.requireNonNull(observations, "observations");
        Objects.requireNonNull(evidence, "evidence");
        TreeMap<String, ProjectionDigestWire> ordered = new TreeMap<>(WireCodec::compareUtf8);
        for (Map.Entry<String, ProjectionDigestWire> entry : digests.entrySet()) {
            ordered.put(Objects.requireNonNull(entry.getKey(), "name"),
                    Objects.requireNonNull(entry.getValue(), "digest"));
        }
        digests = Collections.unmodifiableMap(ordered);
        residuals = List.copyOf(residuals);
    }

    public Result<JsonValue, EncodingFailure> toValue() {
        return WireCodec.toValue(this);
    }

    public static Result<CertificateWire, EncodingFailure> fromValue(JsonValue value) {
        return WireCodec.fromValue(value);
    }

    public Result<byte[], EncodingFailure> canonicalBytes() {
        return WireCodec.canonicalBytes(this);
    }

    public Result<String, EncodingFailure> digest() {
        return WireCodec.digest(this);
    }
}
