import unittest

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
    LiveSet,
    MissingInput,
    ObservationNotPreserved,
    OutstandingEffect,
    OutstandingSignal,
    Rejected,
    Retain,
    Source,
    judge_erasure,
)


class Opaque:
    pass


def empty_live():
    return LiveSet([], [], [], [], [])


def request(target="t", basis=None, removed=(), preserved=()):
    return ErasureRequest(target, basis, removed, preserved)


class JudgmentTests(unittest.TestCase):
    def test_missing_recoverability_is_rejected_before_any_live_reason(self):
        live = LiveSet(["b"], ["t"], ["t"], ["t"], ["t"])
        result = judge_erasure(request(basis="b"), live, None)
        self.assertEqual(result, Rejected(MissingInput.RECOVERABILITY_UNKNOWN))

    def test_undeclared_irrecoverable_is_rejected(self):
        result = judge_erasure(request(preserved=["a"]), empty_live(), Irrecoverable())
        self.assertEqual(result, Rejected(MissingInput.REMOVED_OBSERVATIONS_UNDECLARED))

    def test_five_live_reasons_then_external_reobservation_in_condition_order(self):
        live = LiveSet(["x", "b"], ["t"], ["t"], ["t"], ["t"])
        result = judge_erasure(request(basis="b"), live, ExternalReobservation())
        self.assertEqual(
            result,
            Retain(
                [
                    ActiveBasis("b"),
                    BranchRoot("t"),
                    FutureUse("t"),
                    OutstandingEffect("t"),
                    OutstandingSignal("t"),
                    ExternalReobservationReason(),
                ]
            ),
        )

    def test_observation_reasons_follow_removal_order_with_repeats(self):
        result = judge_erasure(
            request(removed=["a", "c", "a"], preserved=["a"]), empty_live(), Irrecoverable()
        )
        self.assertEqual(
            result,
            Retain([ObservationNotPreserved("a"), ObservationNotPreserved("a")]),
        )

    def test_source_with_preserved_removed_observation_is_dematerialized(self):
        result = judge_erasure(
            request(removed=["a"], preserved=["a"]), empty_live(), Source("ref")
        )
        self.assertIsInstance(result, Dematerialize)
        self.assertEqual(result.witness.target, "t")
        self.assertEqual(result.witness.recoverability, Source("ref"))
        self.assertEqual(result.witness.removed_observations, ("a",))

    def test_opaque_keys_and_witnesses_are_judged_without_equality(self):
        checkpoint = Checkpoint(Opaque(), Opaque())
        result = judge_erasure(request(), empty_live(), checkpoint)
        self.assertIsInstance(result, Dematerialize)
        self.assertIs(result.witness.recoverability, checkpoint)


if __name__ == "__main__":
    unittest.main()
