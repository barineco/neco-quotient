from collections.abc import Hashable
from dataclasses import dataclass


@dataclass(frozen=True)
class DuplicateKey[K]:

    key: K


@dataclass(frozen=True)
class Value[W]:

    value: W


@dataclass(frozen=True)
class Residual[K]:

    key: K


type Applied[K, W] = Value[W] | Residual[K]


class KeyedBlocks[K: Hashable, W]:

    __slots__ = ("_entries", "_index")

    _entries: tuple[tuple[K, W], ...]
    _index: dict[K, W]

    def __init__(self, entries: tuple[tuple[K, W], ...], index: dict[K, W]) -> None:
        self._entries = entries
        self._index = index

    def entries(self) -> tuple[tuple[K, W], ...]:
        return self._entries
