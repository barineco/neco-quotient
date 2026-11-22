package neco.quotient.application;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

public final class Application {

    private Application() {
    }

    public static <K, W> Construction<K, W> keyedBlocksOf(List<Entry<K, W>> entries) {
        List<Entry<K, W>> kept = List.copyOf(entries);
        Map<K, W> index = new HashMap<>(Math.max(16, kept.size() * 2));
        for (Entry<K, W> entry : kept) {
            if (index.containsKey(entry.key())) {
                return new Construction.Duplicate<>(entry.key());
            }
            index.put(entry.key(), entry.value());
        }
        return new Construction.Built<>(new KeyedBlocks<>(kept, index));
    }

    public static <K, W> Applied<K, W> apply(KeyedBlocks<K, W> blocks, K key) {
        Objects.requireNonNull(blocks, "blocks");
        Objects.requireNonNull(key, "key");
        W value = blocks.index().get(key);
        if (value != null) {
            return new Applied.Value<>(value);
        }
        return new Applied.Residual<>(key);
    }
}
