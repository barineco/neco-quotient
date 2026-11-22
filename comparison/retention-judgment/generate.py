import itertools
import json
from pathlib import Path

TARGET = "t"
BASIS = "basis-b"
OTHER_BASIS = "basis-other"
OTHER = "x-other"

BASIS_KINDS = ("none", "hit", "miss")
FLAGS = (False, True)
RECOVERABILITIES = (
    "unspecified",
    "source",
    "checkpoint",
    "replay",
    "external_reobservation",
    "irrecoverable",
)
REMOVED_COUNTS = (0, 1, 2)
OVERLAPS = ("none", "one", "all")
OBSERVATIONS = ("o1", "o2")
UNRELATED_OBSERVATION = "p1"


def recoverability_of(kind):
    if kind == "unspecified":
        return None
    if kind == "source":
        return {"kind": "source", "key": "source-ref"}
    if kind == "checkpoint":
        return {
            "kind": "checkpoint",
            "checkpoint": "checkpoint-ref",
            "witness": "checkpoint-proof",
        }
    if kind == "replay":
        return {"kind": "replay", "derivation": "derivation-proof"}
    if kind == "external_reobservation":
        return {"kind": "external_reobservation"}
    assert kind == "irrecoverable"
    return {"kind": "irrecoverable"}


def listed(hit, target, other):
    return [other, target] if hit else [other]


def preserved_of(removed, overlap):
    if overlap == "none":
        return [UNRELATED_OBSERVATION]
    if overlap == "one":
        return [removed[0], UNRELATED_OBSERVATION]
    return list(reversed(removed))


def realizable(removed_count, overlap):
    return removed_count > 0 or overlap == "none"


def case_of(basis, root, future, effect, signal, recoverability, removed_count, overlap):
    removed = list(OBSERVATIONS[:removed_count])
    name = "-".join(
        [
            f"basis_{basis}",
            f"root_{int(root)}",
            f"future_{int(future)}",
            f"effect_{int(effect)}",
            f"signal_{int(signal)}",
            f"rec_{recoverability}",
            f"removed_{removed_count}",
            f"overlap_{overlap}",
        ]
    )
    return {
        "name": name,
        "request": {
            "target": TARGET,
            "target_basis": None if basis == "none" else BASIS,
            "removed_observations": removed,
            "preserved_observations": preserved_of(removed, overlap),
        },
        "live": {
            "active_bases": listed(basis == "hit", BASIS, OTHER_BASIS),
            "branch_roots": listed(root, TARGET, OTHER),
            "future_uses": listed(future, TARGET, OTHER),
            "outstanding_effects": listed(effect, TARGET, OTHER),
            "outstanding_signals": listed(signal, TARGET, OTHER),
        },
        "recoverability": recoverability_of(recoverability),
    }


def cases():
    rows = []
    for basis, root, future, effect, signal, recoverability, removed_count, overlap in itertools.product(
        BASIS_KINDS, FLAGS, FLAGS, FLAGS, FLAGS, RECOVERABILITIES, REMOVED_COUNTS, OVERLAPS
    ):
        if realizable(removed_count, overlap):
            rows.append(
                case_of(basis, root, future, effect, signal, recoverability, removed_count, overlap)
            )
    return rows


def compact_json(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def main():
    path = Path(__file__).resolve().parent / "cases.json"
    path.write_text(compact_json(cases()), encoding="utf-8")


if __name__ == "__main__":
    main()
