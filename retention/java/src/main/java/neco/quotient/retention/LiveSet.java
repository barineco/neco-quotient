package neco.quotient.retention;

import java.util.List;

public record LiveSet<I, B>(
        List<B> activeBases,
        List<I> branchRoots,
        List<I> futureUses,
        List<I> outstandingEffects,
        List<I> outstandingSignals) {

    public LiveSet {
        activeBases = List.copyOf(activeBases);
        branchRoots = List.copyOf(branchRoots);
        futureUses = List.copyOf(futureUses);
        outstandingEffects = List.copyOf(outstandingEffects);
        outstandingSignals = List.copyOf(outstandingSignals);
    }
}
