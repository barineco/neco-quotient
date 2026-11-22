import itertools
import json
from pathlib import Path

SIZES = (0, 1, 2, 8, 64)
DUPLICATIONS = ("none", "first_again", "middle_again", "triple", "two_keys")
LOOKUPS = ("first", "middle", "last", "absent", "empty")
ABSENT_KEY = "absent"


def key_of(index):
    return f"k{index}"


def value_of(index):
    return f"v{index}"


def middle_of(size):
    return size // 2


def realizable(size, duplication, lookup):
    if lookup == "first" and size < 1:
        return False
    if lookup == "last" and size < 2:
        return False
    if lookup == "middle" and size < 3:
        return False
    if duplication == "first_again" and size < 2:
        return False
    if duplication == "middle_again" and not 1 <= middle_of(size) < size - 1:
        return False
    if duplication == "triple" and size < 3:
        return False
    if duplication == "two_keys" and not 1 <= middle_of(size) < size - 2:
        return False
    return True


def keys_of(size, duplication):
    keys = [key_of(index) for index in range(size)]
    middle = middle_of(size) if size else 0
    if duplication == "first_again":
        keys[size - 1] = keys[0]
    elif duplication == "middle_again":
        keys[size - 1] = keys[middle]
    elif duplication == "triple":
        keys[middle] = keys[0]
        keys[size - 1] = keys[0]
    elif duplication == "two_keys":
        keys[size - 2] = keys[middle]
        keys[size - 1] = keys[0]
    return keys


def lookup_key(keys, lookup):
    if lookup == "first":
        return keys[0]
    if lookup == "middle":
        return keys[middle_of(len(keys))]
    if lookup == "last":
        return keys[-1]
    if lookup == "absent":
        return ABSENT_KEY
    assert lookup == "empty"
    return ""


def case_of(size, duplication, lookup):
    keys = keys_of(size, duplication)
    return {
        "name": f"size_{size}-dup_{duplication}-lookup_{lookup}",
        "entries": [
            {"key": key, "value": value_of(index)} for index, key in enumerate(keys)
        ],
        "lookup": lookup_key(keys, lookup),
    }


def cases():
    return [
        case_of(size, duplication, lookup)
        for size, duplication, lookup in itertools.product(SIZES, DUPLICATIONS, LOOKUPS)
        if realizable(size, duplication, lookup)
    ]


def compact_json(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def main():
    path = Path(__file__).resolve().parent / "cases.json"
    path.write_text(compact_json(cases()), encoding="utf-8")


if __name__ == "__main__":
    main()
