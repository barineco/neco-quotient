package neco.quotient.retention;

import java.util.Objects;

public sealed interface Recoverability<K, W>
        permits Recoverability.Source, Recoverability.Checkpoint, Recoverability.Replay,
        Recoverability.ExternalReobservation, Recoverability.Irrecoverable {

    record Source<K, W>(K key) implements Recoverability<K, W> {

        public Source {
            Objects.requireNonNull(key, "key");
        }
    }

    record Checkpoint<K, W>(K checkpoint, W witness) implements Recoverability<K, W> {

        public Checkpoint {
            Objects.requireNonNull(checkpoint, "checkpoint");
            Objects.requireNonNull(witness, "witness");
        }
    }

    record Replay<K, W>(W derivation) implements Recoverability<K, W> {

        public Replay {
            Objects.requireNonNull(derivation, "derivation");
        }
    }

    record ExternalReobservation<K, W>() implements Recoverability<K, W> {
    }

    record Irrecoverable<K, W>() implements Recoverability<K, W> {
    }
}
