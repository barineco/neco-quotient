package neco.quotient.retention;

import java.util.function.Predicate;

public record LiveMembership<I, B>(
        Predicate<B> activeBasis,
        Predicate<I> branchRoot,
        Predicate<I> futureUse,
        Predicate<I> outstandingEffect,
        Predicate<I> outstandingSignal) {

    public static <I, B> LiveMembership<I, B> ofLiveSet(LiveSet<I, B> live) {
        return new LiveMembership<>(
                live.activeBases()::contains,
                live.branchRoots()::contains,
                live.futureUses()::contains,
                live.outstandingEffects()::contains,
                live.outstandingSignals()::contains);
    }
}
