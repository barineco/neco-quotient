package neco.quotient.application;

import java.util.Objects;

public sealed interface Applied<K, W> permits Applied.Value, Applied.Residual {

    record Value<K, W>(W value) implements Applied<K, W> {

        public Value {
            Objects.requireNonNull(value, "value");
        }
    }

    record Residual<K, W>(K key) implements Applied<K, W> {

        public Residual {
            Objects.requireNonNull(key, "key");
        }
    }
}
