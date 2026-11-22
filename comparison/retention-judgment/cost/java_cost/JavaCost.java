import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import neco.quotient.retention.ErasureDecision;
import neco.quotient.retention.ErasureRequest;
import neco.quotient.retention.LiveMembership;
import neco.quotient.retention.Recoverability;
import neco.quotient.retention.Retention;
import quotientcost.Counter;

public final class JavaCost {
    private JavaCost() {
    }

    private static Set<String> members(String prefix, int count) {
        Set<String> members = new HashSet<>();
        for (int index = 0; index < count; index++) {
            members.add(prefix + index);
        }
        return members;
    }

    public static void main(String[] args) {
        int count = Integer.parseInt(args[0]);
        int calls = Integer.parseInt(args[1]);
        Set<String> activeBases = members("a", count);
        Set<String> branchRoots = members("r", count);
        Set<String> futureUses = members("f", count);
        Set<String> outstandingEffects = members("e", count);
        Set<String> outstandingSignals = members("s", count);
        LiveMembership<String, String> membership = new LiveMembership<>(
                activeBases::contains,
                branchRoots::contains,
                futureUses::contains,
                outstandingEffects::contains,
                outstandingSignals::contains);
        Optional<Recoverability<String, String>> recoverability =
                Optional.of(new Recoverability.Source<String, String>("source"));
        List<ErasureRequest<String, String, String>> requests = new java.util.ArrayList<>();
        for (int step = 0; step < calls; step++) {
            requests.add(new ErasureRequest<String, String, String>(
                    "t" + step, Optional.of("b" + step), List.of(), List.of()));
        }
        int dematerialized = 0;
        long before = Counter.instructions;
        for (ErasureRequest<String, String, String> request : requests) {
            ErasureDecision<String, String, String, String, String> decision =
                    Retention.judgeErasureBy(request, membership, recoverability);
            if (decision instanceof ErasureDecision.Dematerialize<String, String, String, String, String>) {
                dematerialized++;
            }
        }
        long spent = Counter.instructions - before;
        if (dematerialized != calls) {
            throw new IllegalStateException("judgeErasureBy did not dematerialize an absent target");
        }
        System.out.println("{\"count\":" + count + ",\"instructions\":" + spent + "}");
    }
}
