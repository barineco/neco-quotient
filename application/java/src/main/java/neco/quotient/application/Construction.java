package neco.quotient.application;

import java.util.Objects;

public sealed interface Construction<K, W> permits Construction.Built, Construction.Duplicate {

    record Built<K, W>(KeyedBlocks<K, W> blocks) implements Construction<K, W> {

        public Built {
            Objects.requireNonNull(blocks, "blocks");
        }
    }

    record Duplicate<K, W>(K key) implements Construction<K, W> {

        public Duplicate {
            Objects.requireNonNull(key, "key");
        }
    }
}
