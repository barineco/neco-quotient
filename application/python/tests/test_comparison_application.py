import json
import sys
import unittest
from pathlib import Path

from neco_quotient_application import (
    DuplicateKey,
    KeyedBlocks,
    Residual,
    Value,
    apply,
    keyed_blocks_of,
)

COMPARISON_DIR = Path(__file__).resolve().parents[3] / "comparison" / "quotient-application"


def load(name):
    raw = (COMPARISON_DIR / name).read_bytes()
    return raw, json.loads(raw)


def compact_json(value):
    return json.dumps(
        value, sort_keys=True, separators=(",", ":"), ensure_ascii=False
    ).encode("utf-8")


def outcome_of(row):
    entries = [(entry["key"], entry["value"]) for entry in row["entries"]]
    built = keyed_blocks_of(entries)
    if isinstance(built, DuplicateKey):
        return {
            "name": row["name"],
            "construction": {"kind": "duplicate", "key": built.key},
            "application": None,
        }
    assert isinstance(built, KeyedBlocks)
    applied = apply(built, row["lookup"])
    if isinstance(applied, Value):
        wire = {"kind": "value", "value": applied.value}
    else:
        assert isinstance(applied, Residual)
        wire = {"kind": "residual", "key": applied.key}
    return {
        "name": row["name"],
        "construction": {
            "kind": "ok",
            "entries": [{"key": key, "value": value} for key, value in built.entries()],
        },
        "application": wire,
    }


class ApplicationComparisonTests(unittest.TestCase):
    def test_input_files_are_in_canonical_form(self):
        for name in ("cases.json", "lean-outcomes.json"):
            raw, value = load(name)
            self.assertEqual(compact_json(value), raw)

    def test_outcomes_equal_lean_outcomes(self):
        _, corpus = load("cases.json")
        _, lean = load("lean-outcomes.json")
        self.assertEqual([row["name"] for row in corpus], [row["name"] for row in lean])
        differences = [
            row["name"] for row, expected in zip(corpus, lean) if outcome_of(row) != expected
        ]
        print(
            f"quotient-application compared={len(corpus)} diff={len(differences)}",
            file=sys.stderr,
        )
        self.assertEqual(differences, [])

    def test_cases_have_unique_names_and_every_outcome_kind(self):
        _, corpus = load("cases.json")
        _, lean = load("lean-outcomes.json")
        names = [row["name"] for row in corpus]
        self.assertEqual(len(set(names)), len(names))
        kinds = {
            row["construction"]["kind"]
            if row["application"] is None
            else row["construction"]["kind"] + "/" + row["application"]["kind"]
            for row in lean
        }
        self.assertEqual(kinds, {"duplicate", "ok/value", "ok/residual"})


if __name__ == "__main__":
    unittest.main()
