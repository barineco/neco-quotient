package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.arr;
import static neco.quotient.encoding.Suite.certificate;
import static neco.quotient.encoding.Suite.check;
import static neco.quotient.encoding.Suite.digest;
import static neco.quotient.encoding.Suite.obj;
import static neco.quotient.encoding.Suite.ok;
import static neco.quotient.encoding.Suite.same;
import static neco.quotient.encoding.Suite.sameBytes;
import static neco.quotient.encoding.Suite.text;
import static neco.quotient.encoding.Suite.utf8;

import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

final class PreservationTests {

    private PreservationTests() {
    }

    static CertificateWire withDigests(Map<String, ProjectionDigestWire> digests) {
        CertificateWire base = certificate(List.of());
        return new CertificateWire(base.ruleRevision(), base.source(), base.coordinate(), digests,
                base.residuals(), base.observations(), base.evidence());
    }

    static void register(Suite suite) {
        suite.add("decodeThenEncodePreservesBytes", () -> {
            byte[] bytes = utf8("{\"a\":[\"x\",null,true],\"b\":{\"c\":\"d\"}}");
            JsonValue decoded = ok(Encoding.decodeCanonical(bytes));
            sameBytes(bytes, ok(Encoding.canonicalBytes(decoded)), "bytes");
        });
        suite.add("digestNamesAreReadFromObjectKeysInAnyInputOrder", () -> {
            java.util.function.Function<Character, JsonValue> entry = fill -> obj(
                    "digest", text(String.valueOf(fill).repeat(64)),
                    "scope", obj("within_runtime", text("rust")));
            JsonValue forward = obj("p1", entry.apply('a'), "p2", entry.apply('b'), "p3", entry.apply('c'));
            JsonValue reversed = obj("p3", entry.apply('c'), "p2", entry.apply('b'), "p1", entry.apply('a'));
            JsonValue one = Suite.setField(ok(certificate(List.of()).toValue()), "digests", forward);
            JsonValue two = Suite.setField(ok(certificate(List.of()).toValue()), "digests", reversed);
            CertificateWire first = ok(CertificateWire.fromValue(one));
            CertificateWire second = ok(CertificateWire.fromValue(two));
            same(first, second, "wire");
            sameBytes(ok(first.canonicalBytes()), ok(second.canonicalBytes()), "bytes");
            same(ok(first.digest()), ok(second.digest()), "digest");
        });
        suite.add("projectionDigestMapInsertionOrderDoesNotChangeDigest", () -> {
            Map<String, ProjectionDigestWire> one = new LinkedHashMap<>();
            one.put("p1", digest('a'));
            one.put("p3", digest('c'));
            one.put("p2", digest('b'));
            Map<String, ProjectionDigestWire> two = new LinkedHashMap<>();
            two.put("p3", digest('c'));
            two.put("p2", digest('b'));
            two.put("p1", digest('a'));
            CertificateWire first = withDigests(one);
            CertificateWire second = withDigests(two);
            sameBytes(ok(first.canonicalBytes()), ok(second.canonicalBytes()), "bytes");
            same(ok(first.digest()), ok(second.digest()), "digest");
        });
        suite.add("residualOrderDoesNotChangeDigest", () -> {
            JsonValue first = obj("x", text("1"), "y", text("2"));
            JsonValue firstPermuted = obj("y", text("2"), "x", text("1"));
            JsonValue second = arr(text("z"));
            CertificateWire one = certificate(ok(Encoding.normalizeResiduals(List.of(first, second, firstPermuted))));
            CertificateWire two = certificate(ok(Encoding.normalizeResiduals(List.of(second, firstPermuted, first))));
            sameBytes(ok(one.canonicalBytes()), ok(two.canonicalBytes()), "bytes");
            same(ok(one.digest()), ok(two.digest()), "digest");
        });
        suite.add("digestObjectBytesAreCanonicalWithoutRenormalization", () -> {
            Map<String, ProjectionDigestWire> digests = new HashMap<>();
            digests.put("p2", digest('b'));
            digests.put("p1", digest('a'));
            byte[] bytes = ok(withDigests(digests).canonicalBytes());
            JsonValue decoded = ok(Encoding.decodeCanonical(bytes));
            sameBytes(bytes, ok(Encoding.canonicalBytes(decoded)), "bytes");
        });
        suite.add("normalizeResidualsIsIdempotent", () -> {
            List<JsonValue> input = List.of(obj("y", text("2"), "x", text("1")), arr(text("z")),
                    obj("x", text("1"), "y", text("2")));
            List<JsonValue> once = ok(Encoding.normalizeResiduals(input));
            same(once, ok(Encoding.normalizeResiduals(once)), "twice");
        });
        suite.add("normalizeResidualsIsOrderIndependent", () -> {
            JsonValue first = obj("x", text("1"), "y", text("2"));
            JsonValue firstPermuted = obj("y", text("2"), "x", text("1"));
            JsonValue second = obj("k", text("v"));
            same(ok(Encoding.normalizeResiduals(List.of(first, second, firstPermuted))),
                    ok(Encoding.normalizeResiduals(List.of(second, firstPermuted, first))), "order");
        });
        suite.add("normalizeResidualsRemovesDuplicates", () -> {
            JsonValue first = obj("x", text("1"), "y", text("2"));
            JsonValue firstPermuted = obj("y", text("2"), "x", text("1"));
            JsonValue second = arr(text("z"));
            same(2, ok(Encoding.normalizeResiduals(List.of(first, second, firstPermuted))).size(), "size");
        });
        suite.add("digestMapInsertionOrderDoesNotChangeWireBytes", () -> {
            Map<String, ProjectionDigestWire> one = new LinkedHashMap<>();
            one.put("p1", digest('a'));
            one.put("p2", digest('b'));
            one.put("p3", digest('c'));
            Map<String, ProjectionDigestWire> two = new LinkedHashMap<>();
            two.put("p3", digest('c'));
            two.put("p1", digest('a'));
            two.put("p2", digest('b'));
            CertificateWire first = withDigests(one);
            CertificateWire second = withDigests(two);
            sameBytes(ok(first.canonicalBytes()), ok(second.canonicalBytes()), "bytes");
            same(ok(first.digest()), ok(second.digest()), "digest");
            Map<String, ProjectionDigestWire> changed = new LinkedHashMap<>(one);
            changed.put("p2", digest('d'));
            check(!java.util.Arrays.equals(ok(withDigests(changed).canonicalBytes()), ok(second.canonicalBytes())),
                    "a changed digest must change the bytes");
        });
        suite.add("scopeDifferenceForSameNameChangesWireBytes", () -> {
            ProjectionDigestWire cross = new ProjectionDigestWire("a".repeat(64),
                    new DigestScope.CrossLanguage("scheme-1"));
            CertificateWire one = withDigests(Map.of("p1", digest('a')));
            CertificateWire two = withDigests(Map.of("p1", cross));
            check(!java.util.Arrays.equals(ok(one.canonicalBytes()), ok(two.canonicalBytes())), "bytes differ");
        });
    }
}
