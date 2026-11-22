package neco.quotient.retention;

import java.util.List;
import java.util.Objects;
import java.util.Optional;

public record ErasureRequest<I, B, O>(
        I target,
        Optional<B> targetBasis,
        List<O> removedObservations,
        List<O> preservedObservations) {

    public ErasureRequest {
        Objects.requireNonNull(target, "target");
        Objects.requireNonNull(targetBasis, "targetBasis");
        removedObservations = List.copyOf(removedObservations);
        preservedObservations = List.copyOf(preservedObservations);
    }
}
