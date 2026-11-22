package neco.quotient.encoding;

import java.util.Arrays;

public sealed interface EncodingCondition
        permits EncodingCondition.NumberNotCanonical,
                EncodingCondition.DuplicateKey,
                EncodingCondition.NotCanonical,
                EncodingCondition.Parse,
                EncodingCondition.MissingField,
                EncodingCondition.UnknownField,
                EncodingCondition.UnexpectedShape,
                EncodingCondition.ResidualsNotNormalized,
                EncodingCondition.MessageTooLong {

    record NumberNotCanonical(String path) implements EncodingCondition {
    }

    record DuplicateKey(String path, String key) implements EncodingCondition {
    }

    record NotCanonical(byte[] expected, byte[] actual) implements EncodingCondition {
        @Override
        public boolean equals(Object other) {
            return other instanceof NotCanonical that
                    && Arrays.equals(expected, that.expected)
                    && Arrays.equals(actual, that.actual);
        }

        @Override
        public int hashCode() {
            return 31 * Arrays.hashCode(expected) + Arrays.hashCode(actual);
        }

        @Override
        public String toString() {
            return "NotCanonical[expected=" + expected.length + " bytes, actual=" + actual.length + " bytes]";
        }
    }

    record Parse(String message) implements EncodingCondition {
    }

    record MissingField(String field) implements EncodingCondition {
    }

    record UnknownField(String field) implements EncodingCondition {
    }

    record UnexpectedShape(String field, String expected, String actual) implements EncodingCondition {
    }

    record ResidualsNotNormalized(byte[] expected, byte[] actual) implements EncodingCondition {
        @Override
        public boolean equals(Object other) {
            return other instanceof ResidualsNotNormalized that
                    && Arrays.equals(expected, that.expected)
                    && Arrays.equals(actual, that.actual);
        }

        @Override
        public int hashCode() {
            return 31 * Arrays.hashCode(expected) + Arrays.hashCode(actual);
        }

        @Override
        public String toString() {
            return "ResidualsNotNormalized[expected=" + expected.length + " bytes, actual=" + actual.length
                    + " bytes]";
        }
    }

    record MessageTooLong(long length, long maximum) implements EncodingCondition {
    }
}
