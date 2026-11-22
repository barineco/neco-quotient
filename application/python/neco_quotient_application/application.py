from collections.abc import Hashable, Iterable

from .model import Applied, DuplicateKey, KeyedBlocks, Residual, Value


def keyed_blocks_of[K: Hashable, W](
    entries: Iterable[tuple[K, W]],
) -> KeyedBlocks[K, W] | DuplicateKey[K]:
    kept = tuple(entries)
    index: dict[K, W] = {}
    for key, value in kept:
        if key in index:
            return DuplicateKey(key)
        index[key] = value
    return KeyedBlocks(kept, index)


def apply[K: Hashable, W](blocks: KeyedBlocks[K, W], key: K) -> Applied[K, W]:
    index = blocks._index
    if key in index:
        return Value(index[key])
    return Residual(key)
