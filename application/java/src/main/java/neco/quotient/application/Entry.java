package neco.quotient.application;

import java.util.Objects;

public record Entry<K, W>(K key, W value) {

    public Entry {
        Objects.requireNonNull(key, "key");
        Objects.requireNonNull(value, "value");
    }
}
