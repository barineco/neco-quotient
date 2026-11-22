package neco.quotient.encoding;

import java.util.List;

public record EncodingFailure(String operation, EncodingCondition condition, List<EncodingFailure> contributing) {

    public EncodingFailure {
        contributing = List.copyOf(contributing);
    }

    static EncodingFailure of(String operation, EncodingCondition condition) {
        return new EncodingFailure(operation, condition, List.of());
    }

    static EncodingFailure wrap(String operation, EncodingFailure inner) {
        return new EncodingFailure(operation, inner.condition(), List.of(inner));
    }

    public String conditionName() {
        return switch (condition) {
            case EncodingCondition.NumberNotCanonical c -> "number_not_canonical";
            case EncodingCondition.DuplicateKey c -> "duplicate_key";
            case EncodingCondition.NotCanonical c -> "not_canonical";
            case EncodingCondition.Parse c -> "parse_failed";
            case EncodingCondition.MissingField c -> "missing_field";
            case EncodingCondition.UnknownField c -> "unknown_field";
            case EncodingCondition.UnexpectedShape c -> "unexpected_shape";
            case EncodingCondition.ResidualsNotNormalized c -> "residuals_not_normalized";
            case EncodingCondition.MessageTooLong c -> "message_too_long";
        };
    }
}
