package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.arr;
import static neco.quotient.encoding.Suite.certificate;
import static neco.quotient.encoding.Suite.check;
import static neco.quotient.encoding.Suite.failure;
import static neco.quotient.encoding.Suite.obj;
import static neco.quotient.encoding.Suite.ok;
import static neco.quotient.encoding.Suite.same;
import static neco.quotient.encoding.Suite.sameBytes;
import static neco.quotient.encoding.Suite.text;
import static neco.quotient.encoding.Suite.utf8;

import java.util.List;
import java.util.Map;

final class SurrogateTests {

    private static final String LONE_HIGH = "a\ud800b";
    private static final String LONE_LOW = "\udc00";

    private SurrogateTests() {
    }

    private static void parseFailed(EncodingFailure failed, String operation) {
        same("parse_failed", failed.conditionName(), "condition");
        same(operation, failed.operation(), "operation");
    }

    static void register(Suite suite) {
        suite.add("canonicalBytesRejectsUnpairedSurrogateInString", () -> {
            parseFailed(failure(Encoding.canonicalBytes(text(LONE_HIGH))), "canonical_bytes");
            parseFailed(failure(Encoding.canonicalBytes(arr(text(LONE_LOW)))), "canonical_bytes");
        });
        suite.add("canonicalBytesRejectsUnpairedSurrogateInObjectKey", () ->
                parseFailed(failure(Encoding.canonicalBytes(obj(LONE_HIGH, text("x")))), "canonical_bytes"));
        suite.add("canonicalBytesAcceptsPairedSurrogate", () ->
                sameBytes(utf8("\"\ud83d\ude00\""), ok(Encoding.canonicalBytes(text("\ud83d\ude00"))), "bytes"));
        suite.add("normalizeResidualsRejectsUnpairedSurrogate", () -> {
            parseFailed(failure(Encoding.normalizeResiduals(List.of(text(LONE_HIGH)))), "normalize_residuals");
            parseFailed(failure(Encoding.normalizeResiduals(List.of(obj(LONE_LOW, text("x"))))),
                    "normalize_residuals");
        });
        suite.add("toValueRejectsUnpairedSurrogate", () -> {
            CertificateWire base = certificate(List.of());
            CertificateWire inRevision = new CertificateWire(LONE_HIGH, base.source(), base.coordinate(),
                    Map.of(), base.residuals(), base.observations(), base.evidence());
            parseFailed(failure(inRevision.toValue()), "to_value");
            CertificateWire inCoordinate = new CertificateWire(base.ruleRevision(), base.source(),
                    obj("k", arr(text(LONE_LOW))), Map.of(), base.residuals(), base.observations(),
                    base.evidence());
            parseFailed(failure(inCoordinate.toValue()), "to_value");
            CertificateWire inDigestName = new CertificateWire(base.ruleRevision(), base.source(),
                    base.coordinate(), Map.of(LONE_HIGH, Suite.digest('a')), base.residuals(),
                    base.observations(), base.evidence());
            parseFailed(failure(inDigestName.toValue()), "to_value");
            CertificateWire inResidual = certificate(List.of(text(LONE_HIGH)));
            check(failure(inResidual.toValue()).conditionName().equals("parse_failed"), "residual");
        });
        suite.add("decodeCanonicalRejectsUnpairedSurrogateEscape", () -> {
            parseFailed(failure(Encoding.decodeCanonical(utf8("\"\\ud800\""))), "decode_canonical");
            parseFailed(failure(Encoding.decodeCanonical(utf8("\"\\udc00\""))), "decode_canonical");
            same("not_canonical",
                    failure(Encoding.decodeCanonical(utf8("\"\\ud83d\\ude00\""))).conditionName(), "pair");
        });
    }
}
