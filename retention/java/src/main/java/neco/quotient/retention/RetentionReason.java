package neco.quotient.retention;

import java.util.Objects;

public sealed interface RetentionReason<I, B, O>
        permits RetentionReason.ActiveBasis, RetentionReason.BranchRoot, RetentionReason.FutureUse,
        RetentionReason.OutstandingEffect, RetentionReason.OutstandingSignal,
        RetentionReason.ExternalReobservation, RetentionReason.ObservationNotPreserved {

    record ActiveBasis<I, B, O>(B basis) implements RetentionReason<I, B, O> {

        public ActiveBasis {
            Objects.requireNonNull(basis, "basis");
        }
    }

    record BranchRoot<I, B, O>(I target) implements RetentionReason<I, B, O> {

        public BranchRoot {
            Objects.requireNonNull(target, "target");
        }
    }

    record FutureUse<I, B, O>(I target) implements RetentionReason<I, B, O> {

        public FutureUse {
            Objects.requireNonNull(target, "target");
        }
    }

    record OutstandingEffect<I, B, O>(I target) implements RetentionReason<I, B, O> {

        public OutstandingEffect {
            Objects.requireNonNull(target, "target");
        }
    }

    record OutstandingSignal<I, B, O>(I target) implements RetentionReason<I, B, O> {

        public OutstandingSignal {
            Objects.requireNonNull(target, "target");
        }
    }

    record ExternalReobservation<I, B, O>() implements RetentionReason<I, B, O> {
    }

    record ObservationNotPreserved<I, B, O>(O observation) implements RetentionReason<I, B, O> {

        public ObservationNotPreserved {
            Objects.requireNonNull(observation, "observation");
        }
    }
}
