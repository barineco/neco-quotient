package neco.quotient.retention;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public final class Retention {

    private Retention() {
    }

    public static <I, B, K, W, O> ErasureDecision<I, B, K, W, O> judgeErasure(
            ErasureRequest<I, B, O> request,
            LiveSet<I, B> live,
            Optional<Recoverability<K, W>> recoverability) {
        return judgeErasureBy(request, LiveMembership.ofLiveSet(live), recoverability);
    }

    public static <I, B, K, W, O> ErasureDecision<I, B, K, W, O> judgeErasureBy(
            ErasureRequest<I, B, O> request,
            LiveMembership<I, B> live,
            Optional<Recoverability<K, W>> recoverability) {
        if (recoverability.isEmpty()) {
            return new ErasureDecision.Rejected<>(MissingInput.RECOVERABILITY_UNKNOWN);
        }
        Recoverability<K, W> recovered = recoverability.get();
        if (recovered instanceof Recoverability.Irrecoverable<K, W> && request.removedObservations().isEmpty()) {
            return new ErasureDecision.Rejected<>(MissingInput.REMOVED_OBSERVATIONS_UNDECLARED);
        }

        I target = request.target();
        List<RetentionReason<I, B, O>> reasons = new ArrayList<>();
        if (request.targetBasis().isPresent()) {
            B basis = request.targetBasis().get();
            if (live.activeBasis().test(basis)) {
                reasons.add(new RetentionReason.ActiveBasis<>(basis));
            }
        }
        if (live.branchRoot().test(target)) {
            reasons.add(new RetentionReason.BranchRoot<>(target));
        }
        if (live.futureUse().test(target)) {
            reasons.add(new RetentionReason.FutureUse<>(target));
        }
        if (live.outstandingEffect().test(target)) {
            reasons.add(new RetentionReason.OutstandingEffect<>(target));
        }
        if (live.outstandingSignal().test(target)) {
            reasons.add(new RetentionReason.OutstandingSignal<>(target));
        }
        if (recovered instanceof Recoverability.ExternalReobservation<K, W>) {
            reasons.add(new RetentionReason.ExternalReobservation<>());
        }
        if (recovered instanceof Recoverability.Irrecoverable<K, W>) {
            for (O observation : request.removedObservations()) {
                if (request.preservedObservations().contains(observation)) {
                    reasons.add(new RetentionReason.ObservationNotPreserved<>(observation));
                }
            }
        }

        if (reasons.isEmpty()) {
            return new ErasureDecision.Dematerialize<>(
                    new DematerializeWitness<>(target, recovered, request.removedObservations()));
        }
        return new ErasureDecision.Retain<>(reasons);
    }
}
