import java.util.ArrayList;
import java.util.List;
import neco.quotient.application.Applied;
import neco.quotient.application.Application;
import neco.quotient.application.Construction;
import neco.quotient.application.Entry;
import quotientcost.Counter;

public final class JavaCost {
    private JavaCost() {
    }

    public static void main(String[] args) {
        int count = Integer.parseInt(args[0]);
        List<String> keys = new ArrayList<>();
        List<Entry<String, Integer>> entries = new ArrayList<>();
        for (int index = 0; index < count; index++) {
            String key = "k" + index;
            keys.add(key);
            entries.add(new Entry<>(key, index));
        }
        Construction<String, Integer> built = Application.keyedBlocksOf(entries);
        if (!(built instanceof Construction.Built<String, Integer> ok)) {
            throw new IllegalStateException("construction failed");
        }
        int found = 0;
        long before = Counter.instructions;
        for (int step = 0; step < count; step++) {
            String key = keys.get((int) ((long) step * 7919 % count));
            if (Application.apply(ok.blocks(), key) instanceof Applied.Value<String, Integer>) {
                found++;
            }
        }
        long spent = Counter.instructions - before;
        if (found != count) {
            throw new IllegalStateException("apply did not return a value for a present key");
        }
        System.out.println("{\"count\":" + count + ",\"instructions\":" + spent + "}");
    }
}
