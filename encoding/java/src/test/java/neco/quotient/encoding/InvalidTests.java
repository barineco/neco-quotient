package neco.quotient.encoding;

import static neco.quotient.encoding.Suite.arr;
import static neco.quotient.encoding.Suite.certificate;
import static neco.quotient.encoding.Suite.check;
import static neco.quotient.encoding.Suite.failure;
import static neco.quotient.encoding.Suite.nul;
import static neco.quotient.encoding.Suite.number;
import static neco.quotient.encoding.Suite.obj;
import static neco.quotient.encoding.Suite.ok;
import static neco.quotient.encoding.Suite.same;
import static neco.quotient.encoding.Suite.setField;
import static neco.quotient.encoding.Suite.text;
import static neco.quotient.encoding.Suite.utf8;

import java.util.List;
import java.util.Map;

final class InvalidTests {

    private InvalidTests() {
    }

    private static JsonValue digestValue(char fill) {
        return obj("digest", text(String.valueOf(fill).repeat(64)), "scope", obj("within_runtime", text("rust")));
    }

    private static JsonValue valid() {
        return ok(certificate(List.of()).toValue());
    }

    private static void numberRejectedByFromValue(JsonValue value) {
        EncodingFailure failed = failure(CertificateWire.fromValue(value));
        same("from_value", failed.operation(), "operation");
        check(!failed.contributing().isEmpty()
                && failed.contributing().get(0).condition() instanceof EncodingCondition.NumberNotCanonical,
                "inner failure must be number_not_canonical");
    }

    private static String nested(int depth, String shape) {
        String inner = null;
        for (int level = depth; level >= 1; level--) {
            boolean isArray = shape.equals("array") || (shape.equals("alternating") && level % 2 == 1);
            if (isArray) {
                inner = "[" + (inner == null ? "" : inner) + "]";
            } else {
                inner = inner == null ? "{}" : "{\"a\":" + inner + "}";
            }
        }
        return inner;
    }

    static void register(Suite suite) {
        suite.add("decodeDepthLimitMatchesTheReferenceParser", () -> {
            for (String shape : List.of("array", "object", "alternating")) {
                ok(Encoding.decodeCanonical(utf8(nested(128, shape))));
                same("parse_failed", failure(Encoding.decodeCanonical(utf8(nested(129, shape)))).conditionName(),
                        shape + " at depth 129");
            }
        });
        suite.add("numberInDecodedBytesIsRejected", () -> same("number_not_canonical",
                failure(Encoding.decodeCanonical(utf8("{\"n\":1}"))).conditionName(), "condition"));
        suite.add("nonCanonicalEscapeIsRejected", () -> same("not_canonical",
                failure(Encoding.decodeCanonical(utf8("{\"a\":\"\\u0041\"}"))).conditionName(), "condition"));
        suite.add("duplicateKeyIsRejectedByDecode", () -> same("duplicate_key",
                failure(Encoding.decodeCanonical(utf8("{\"a\":\"x\",\"a\":\"y\"}"))).conditionName(), "condition"));
        suite.add("whitespaceIsNotCanonical", () -> same("not_canonical",
                failure(Encoding.decodeCanonical(utf8("{ \"a\":\"b\"}"))).conditionName(), "condition"));
        suite.add("unsortedKeysAreNotCanonical", () -> same("not_canonical",
                failure(Encoding.decodeCanonical(utf8("{\"b\":\"x\",\"a\":\"y\"}"))).conditionName(), "condition"));
        suite.add("numberIsRejected", () -> {
            same("number_not_canonical", failure(Encoding.canonicalBytes(number("1"))).conditionName(), "scalar");
            same("number_not_canonical",
                    failure(Encoding.canonicalBytes(obj("n", number("2.5")))).conditionName(), "nested");
        });
        suite.add("duplicateKeyIsRejected", () -> {
            EncodingFailure failed = failure(Encoding.canonicalBytes(obj("a", text("x"), "a", text("y"))));
            check(failed.condition() instanceof EncodingCondition.DuplicateKey duplicate
                    && duplicate.key().equals("a"), "duplicate key a");
        });
        suite.add("missingFieldIsReported", () -> {
            JsonValue value = obj("rule_revision", text("r"),
                    "source", obj("identity", text("s"), "revision", text("v")),
                    "coordinate", nul(), "digests", obj(), "residuals", arr(), "evidence", nul());
            EncodingFailure failed = failure(CertificateWire.fromValue(value));
            same("from_value", failed.operation(), "operation");
            same(new EncodingCondition.MissingField("observations"), failed.condition(), "condition");
        });
        suite.add("unknownFieldIsRejectedByFromValue", () -> {
            EncodingFailure failed = failure(CertificateWire.fromValue(Suite.push(valid(), "extra", nul())));
            same(new EncodingCondition.UnknownField("extra"), failed.condition(), "condition");
        });
        suite.add("unexpectedShapeReportsObservedKind", () -> {
            EncodingFailure failed = failure(
                    CertificateWire.fromValue(setField(valid(), "rule_revision", number("1"))));
            same("from_value", failed.operation(), "operation");
            check(failed.condition() instanceof EncodingCondition.UnexpectedShape shape
                    && shape.actual().equals("number"), "actual number");
        });
        suite.add("nonNormalResidualsAreRejectedByToValue", () -> {
            CertificateWire unsorted = certificate(List.of(obj("b", text("2")), obj("a", text("1"))));
            same("residuals_not_normalized", failure(unsorted.toValue()).conditionName(), "condition");
        });
        suite.add("duplicateKeyCertificateIsRejectedByFromValue", () -> {
            EncodingFailure failed = failure(
                    CertificateWire.fromValue(Suite.push(valid(), "rule_revision", text("other"))));
            same("from_value", failed.operation(), "operation");
            check(failed.condition() instanceof EncodingCondition.DuplicateKey duplicate
                    && duplicate.key().equals("rule_revision"), "duplicate rule_revision");
        });
        suite.add("nonNormalResidualsAreRejectedByFromValue", () -> {
            JsonValue value = setField(valid(), "residuals",
                    arr(obj("b", text("2")), obj("a", text("1"))));
            EncodingFailure failed = failure(CertificateWire.fromValue(value));
            same("from_value", failed.operation(), "operation");
            check(failed.condition() instanceof EncodingCondition.ResidualsNotNormalized, "condition");
        });
        suite.add("numberInCoordinateIsRejectedByFromValue", () -> {
            JsonValue value = setField(valid(), "coordinate", obj("n", number("2.5")));
            EncodingFailure failed = failure(CertificateWire.fromValue(value));
            same("from_value", failed.operation(), "operation");
            check(failed.condition() instanceof EncodingCondition.NumberNotCanonical, "condition");
        });
        suite.add("digestsAsArrayAreRejectedByFromValue", () -> {
            JsonValue value = setField(valid(), "digests", arr(obj(
                    "digest", text("a".repeat(64)), "projection", text("p1"),
                    "scope", obj("within_runtime", text("rust")))));
            EncodingFailure failed = failure(CertificateWire.fromValue(value));
            same("from_value", failed.operation(), "operation");
            same(new EncodingCondition.UnexpectedShape("digests", "object", "array"), failed.condition(),
                    "condition");
        });
        suite.add("duplicateDigestNameIsRejectedBeforeMapConversion", () -> {
            JsonValue value = setField(valid(), "digests",
                    obj("p1", digestValue('a'), "p1", digestValue('b')));
            EncodingFailure failed = failure(CertificateWire.fromValue(value));
            same("from_value", failed.operation(), "operation");
            same(new EncodingCondition.DuplicateKey("digests", "p1"), failed.condition(), "condition");
        });
        suite.add("projectionFieldInsideADigestEntryIsRejected", () -> {
            JsonValue entry = Suite.push(digestValue('a'), "projection", text("p1"));
            JsonValue value = setField(valid(), "digests", obj("p1", entry));
            same(new EncodingCondition.UnknownField("projection"),
                    failure(CertificateWire.fromValue(value)).condition(), "condition");
        });
        suite.add("digestEntryWithoutScopeIsReportedAsMissing", () -> {
            JsonValue entry = obj("digest", text("a".repeat(64)));
            JsonValue value = setField(valid(), "digests", obj("p1", entry));
            same(new EncodingCondition.MissingField("scope"),
                    failure(CertificateWire.fromValue(value)).condition(), "condition");
        });
        suite.add("digestScopeWithTwoKindsIsRejected", () -> {
            JsonValue scope = obj("within_runtime", text("rust"), "cross_language", text("sha256"));
            JsonValue entry = obj("digest", text("a".repeat(64)), "scope", scope);
            JsonValue value = setField(valid(), "digests", obj("p1", entry));
            EncodingFailure failed = failure(CertificateWire.fromValue(value));
            check(failed.condition() instanceof EncodingCondition.UnexpectedShape shape
                    && shape.field().equals("scope"), "condition");
        });
        suite.add("numberInObservationsIsRejectedByFromValue", () ->
                numberRejectedByFromValue(setField(valid(), "observations", obj("n", number("2.5")))));
        suite.add("numberInEvidenceIsRejectedByFromValue", () ->
                numberRejectedByFromValue(setField(valid(), "evidence", arr(number("1")))));
        suite.add("numberInResidualIsRejectedByFromValue", () ->
                numberRejectedByFromValue(setField(valid(), "residuals", arr(obj("n", number("1"))))));
        suite.add("numberInCoordinateFailsCanonicalBytesAndDigest", () -> {
            CertificateWire base = certificate(List.of());
            CertificateWire wire = new CertificateWire(base.ruleRevision(), base.source(),
                    obj("n", number("2.5")), Map.of(), base.residuals(), base.observations(), base.evidence());
            EncodingFailure bytesFailure = failure(wire.canonicalBytes());
            same("canonical_bytes", bytesFailure.operation(), "operation");
            check(!bytesFailure.contributing().isEmpty(), "contributing");
            same("digest", failure(wire.digest()).operation(), "digest operation");
        });
    }
}
