package neco.quotient.retention;

import java.util.List;
import java.util.Objects;

public record DematerializeWitness<I, K, W, O>(
        I target,
        Recoverability<K, W> recoverability,
        List<O> removedObservations) {

    public DematerializeWitness {
        Objects.requireNonNull(target, "target");
        Objects.requireNonNull(recoverability, "recoverability");
        removedObservations = List.copyOf(removedObservations);
    }
}
