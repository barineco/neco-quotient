package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.arr;
import static neco.quotient.encoding.Suite.check;
import static neco.quotient.encoding.Suite.nul;
import static neco.quotient.encoding.Suite.obj;
import static neco.quotient.encoding.Suite.ok;
import static neco.quotient.encoding.Suite.same;
import static neco.quotient.encoding.Suite.sameBytes;
import static neco.quotient.encoding.Suite.text;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

final class RoundtripTests {

    private RoundtripTests() {
    }

    static CertificateWire sample() {
        Map<String, ProjectionDigestWire> digests = new HashMap<>();
        digests.put("graph", new ProjectionDigestWire("0".repeat(64), new DigestScope.WithinRuntime("rust")));
        digests.put("metadata", new ProjectionDigestWire("f".repeat(64), new DigestScope.CrossLanguage("scheme-1")));
        return new CertificateWire(
                "rule-r1",
                new SourceRefWire("source-a", "rev-1"),
                obj("axis", text("a"), "zone", arr(nul(), new JsonValue.Bool(true))),
                digests,
                List.of(obj("a", text("1"), "b", text("2"))),
                obj("count", text("2"), "unit", text("m")),
                arr(obj("id", text("e1"), "kind", text("k"))));
    }

    static void register(Suite suite) {
        suite.add("certificateSurvivesValueAndBytesRoundtrip", () -> {
            CertificateWire original = sample();
            byte[] bytes = ok(Encoding.canonicalBytes(ok(original.toValue())));
            JsonValue decoded = ok(Encoding.decodeCanonical(bytes));
            CertificateWire restored = ok(CertificateWire.fromValue(decoded));
            same(original, restored, "restored");
        });
        suite.add("unsortedCoordinateKeysSurviveBytesRoundtrip", () -> {
            CertificateWire sample = sample();
            CertificateWire original = new CertificateWire(sample.ruleRevision(), sample.source(),
                    obj("zeta", text("z"), "alpha", text("a")), sample.digests(), sample.residuals(),
                    sample.observations(), sample.evidence());
            byte[] bytes = ok(original.canonicalBytes());
            CertificateWire restored = ok(CertificateWire.fromValue(ok(Encoding.decodeCanonical(bytes))));
            sameBytes(bytes, ok(restored.canonicalBytes()), "bytes");
        });
        suite.add("digestMapSurvivesRoundtripWithEachScopeKind", () -> {
            CertificateWire original = sample();
            byte[] bytes = ok(original.canonicalBytes());
            CertificateWire restored = ok(CertificateWire.fromValue(ok(Encoding.decodeCanonical(bytes))));
            same(2, restored.digests().size(), "size");
            same(original.digests().get("metadata"), restored.digests().get("metadata"), "metadata");
            same(original.digests().get("graph"), restored.digests().get("graph"), "graph");
        });
        suite.add("absentProjectionNameIsNotInventedByRoundtrip", () -> {
            CertificateWire sample = sample();
            Map<String, ProjectionDigestWire> digests = new HashMap<>(sample.digests());
            digests.remove("metadata");
            CertificateWire original = new CertificateWire(sample.ruleRevision(), sample.source(),
                    sample.coordinate(), digests, sample.residuals(), sample.observations(), sample.evidence());
            CertificateWire restored = ok(CertificateWire.fromValue(ok(Encoding.decodeCanonical(
                    ok(original.canonicalBytes())))));
            same(1, restored.digests().size(), "size");
            check(!restored.digests().containsKey("metadata"), "metadata must stay absent");
        });
    }
}
