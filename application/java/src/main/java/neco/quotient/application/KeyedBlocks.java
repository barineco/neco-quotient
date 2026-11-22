package neco.quotient.application;

import java.util.List;
import java.util.Map;

public final class KeyedBlocks<K, W> {

    private final List<Entry<K, W>> entries;
    private final Map<K, W> index;

    KeyedBlocks(List<Entry<K, W>> entries, Map<K, W> index) {
        this.entries = entries;
        this.index = index;
    }

    public List<Entry<K, W>> entries() {
        return entries;
    }

    Map<K, W> index() {
        return index;
    }
}
