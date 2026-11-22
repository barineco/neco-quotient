package neco.quotient.retention;

import java.util.List;
import java.util.Objects;

public sealed interface ErasureDecision<I, B, K, W, O>
        permits ErasureDecision.Dematerialize, ErasureDecision.Retain, ErasureDecision.Rejected {

    record Dematerialize<I, B, K, W, O>(DematerializeWitness<I, K, W, O> witness)
            implements ErasureDecision<I, B, K, W, O> {

        public Dematerialize {
            Objects.requireNonNull(witness, "witness");
        }
    }

    record Retain<I, B, K, W, O>(List<RetentionReason<I, B, O>> reasons)
            implements ErasureDecision<I, B, K, W, O> {

        public Retain {
            reasons = List.copyOf(reasons);
        }
    }

    record Rejected<I, B, K, W, O>(MissingInput missing) implements ErasureDecision<I, B, K, W, O> {

        public Rejected {
            Objects.requireNonNull(missing, "missing");
        }
    }
}
