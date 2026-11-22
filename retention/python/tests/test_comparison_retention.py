import json
import sys
import unittest
from pathlib import Path

from neco_quotient_retention import (
    ActiveBasis,
    BranchRoot,
    Checkpoint,
    Dematerialize,
    ErasureRequest,
    ExternalReobservation,
    ExternalReobservationReason,
    FutureUse,
    Irrecoverable,
    LiveMembership,
    LiveSet,
    ObservationNotPreserved,
    OutstandingEffect,
    OutstandingSignal,
    Rejected,
    Replay,
    Retain,
    Source,
    judge_erasure,
    judge_erasure_by,
)

COMPARISON_DIR = Path(__file__).resolve().parents[3] / "comparison" / "retention-judgment"


def load(name):
    raw = (COMPARISON_DIR / name).read_bytes()
    return raw, json.loads(raw)


def compact_json(value):
    return json.dumps(
        value, sort_keys=True, separators=(",", ":"), ensure_ascii=False
    ).encode("utf-8")


def recoverability_of(wire):
    if wire is None:
        return None
    kind = wire["kind"]
    if kind == "source":
        return Source(wire["key"])
    if kind == "checkpoint":
        return Checkpoint(wire["checkpoint"], wire["witness"])
    if kind == "replay":
        return Replay(wire["derivation"])
    if kind == "external_reobservation":
        return ExternalReobservation()
    assert kind == "irrecoverable"
    return Irrecoverable()


def recoverability_json(value):
    if isinstance(value, Source):
        return {"kind": "source", "key": value.key}
    if isinstance(value, Checkpoint):
        return {"kind": "checkpoint", "checkpoint": value.checkpoint, "witness": value.witness}
    if isinstance(value, Replay):
        return {"kind": "replay", "derivation": value.derivation}
    if isinstance(value, ExternalReobservation):
        return {"kind": "external_reobservation"}
    assert isinstance(value, Irrecoverable)
    return {"kind": "irrecoverable"}


def reason_json(reason):
    if isinstance(reason, ActiveBasis):
        return {"kind": "active_basis", "value": reason.basis}
    if isinstance(reason, BranchRoot):
        return {"kind": "branch_root", "value": reason.target}
    if isinstance(reason, FutureUse):
        return {"kind": "future_use", "value": reason.target}
    if isinstance(reason, OutstandingEffect):
        return {"kind": "outstanding_effect", "value": reason.target}
    if isinstance(reason, OutstandingSignal):
        return {"kind": "outstanding_signal", "value": reason.target}
    if isinstance(reason, ExternalReobservationReason):
        return {"kind": "external_reobservation"}
    assert isinstance(reason, ObservationNotPreserved)
    return {"kind": "observation_not_preserved", "value": reason.observation}


def decision_json(decision):
    if isinstance(decision, Dematerialize):
        witness = decision.witness
        return {
            "kind": "dematerialize",
            "witness": {
                "target": witness.target,
                "recoverability": recoverability_json(witness.recoverability),
                "removed_observations": list(witness.removed_observations),
            },
        }
    if isinstance(decision, Retain):
        return {"kind": "retain", "reasons": [reason_json(r) for r in decision.reasons]}
    assert isinstance(decision, Rejected)
    return {"kind": "rejected", "missing": decision.missing.value}


def outcome_of(row):
    request = row["request"]
    live = row["live"]
    decision = judge_erasure(
        ErasureRequest(
            request["target"],
            request["target_basis"],
            request["removed_observations"],
            request["preserved_observations"],
        ),
        LiveSet(
            live["active_bases"],
            live["branch_roots"],
            live["future_uses"],
            live["outstanding_effects"],
            live["outstanding_signals"],
        ),
        recoverability_of(row["recoverability"]),
    )
    return {"name": row["name"], "decision": decision_json(decision)}


def outcome_by_of(row):
    request = row["request"]
    live = row["live"]
    active_bases = list(live["active_bases"])
    branch_roots = list(live["branch_roots"])
    future_uses = list(live["future_uses"])
    outstanding_effects = list(live["outstanding_effects"])
    outstanding_signals = list(live["outstanding_signals"])
    decision = judge_erasure_by(
        ErasureRequest(
            request["target"],
            request["target_basis"],
            request["removed_observations"],
            request["preserved_observations"],
        ),
        LiveMembership(
            active_basis=lambda basis: basis in active_bases,
            branch_root=lambda target: target in branch_roots,
            future_use=lambda target: target in future_uses,
            outstanding_effect=lambda target: target in outstanding_effects,
            outstanding_signal=lambda target: target in outstanding_signals,
        ),
        recoverability_of(row["recoverability"]),
    )
    return {"name": row["name"], "decision": decision_json(decision)}


class RetentionComparisonTests(unittest.TestCase):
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
            f"retention-judgment compared={len(corpus)} diff={len(differences)}",
            file=sys.stderr,
        )
        self.assertEqual(differences, [])

    def test_outcomes_by_equal_lean_outcomes(self):
        _, corpus = load("cases.json")
        _, lean = load("lean-outcomes.json")
        self.assertEqual([row["name"] for row in corpus], [row["name"] for row in lean])
        differences = [
            row["name"] for row, expected in zip(corpus, lean) if outcome_by_of(row) != expected
        ]
        print(
            f"retention-judgment-by compared={len(corpus)} diff={len(differences)}",
            file=sys.stderr,
        )
        self.assertEqual(differences, [])

    def test_cases_have_unique_names_and_every_decision_kind(self):
        _, corpus = load("cases.json")
        _, lean = load("lean-outcomes.json")
        names = [row["name"] for row in corpus]
        self.assertEqual(len(set(names)), len(names))
        kinds = {row["decision"]["kind"] for row in lean}
        self.assertEqual(kinds, {"dematerialize", "retain", "rejected"})


if __name__ == "__main__":
    unittest.main()
