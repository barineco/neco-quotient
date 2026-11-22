from collections.abc import Callable, Sequence
from dataclasses import dataclass
from enum import Enum


@dataclass(frozen=True)
class LiveSet[I, B]:

    active_bases: Sequence[B]
    branch_roots: Sequence[I]
    future_uses: Sequence[I]
    outstanding_effects: Sequence[I]
    outstanding_signals: Sequence[I]

    def __post_init__(self) -> None:
        object.__setattr__(self, "active_bases", tuple(self.active_bases))
        object.__setattr__(self, "branch_roots", tuple(self.branch_roots))
        object.__setattr__(self, "future_uses", tuple(self.future_uses))
        object.__setattr__(self, "outstanding_effects", tuple(self.outstanding_effects))
        object.__setattr__(self, "outstanding_signals", tuple(self.outstanding_signals))


@dataclass(frozen=True)
class LiveMembership[I, B]:

    active_basis: Callable[[B], bool]
    branch_root: Callable[[I], bool]
    future_use: Callable[[I], bool]
    outstanding_effect: Callable[[I], bool]
    outstanding_signal: Callable[[I], bool]

    @staticmethod
    def of_live_set(live: LiveSet[I, B]) -> "LiveMembership[I, B]":
        return LiveMembership(
            active_basis=lambda basis: basis in live.active_bases,
            branch_root=lambda target: target in live.branch_roots,
            future_use=lambda target: target in live.future_uses,
            outstanding_effect=lambda target: target in live.outstanding_effects,
            outstanding_signal=lambda target: target in live.outstanding_signals,
        )


@dataclass(frozen=True)
class Source[K]:

    key: K


@dataclass(frozen=True)
class Checkpoint[K, W]:

    checkpoint: K
    witness: W


@dataclass(frozen=True)
class Replay[W]:

    derivation: W


@dataclass(frozen=True)
class ExternalReobservation:
    pass


@dataclass(frozen=True)
class Irrecoverable:
    pass


type Recoverability[K, W] = (
    Source[K] | Checkpoint[K, W] | Replay[W] | ExternalReobservation | Irrecoverable
)


@dataclass(frozen=True)
class ErasureRequest[I, B, O]:

    target: I
    target_basis: B | None
    removed_observations: Sequence[O]
    preserved_observations: Sequence[O]

    def __post_init__(self) -> None:
        object.__setattr__(self, "removed_observations", tuple(self.removed_observations))
        object.__setattr__(self, "preserved_observations", tuple(self.preserved_observations))


@dataclass(frozen=True)
class ActiveBasis[B]:

    basis: B


@dataclass(frozen=True)
class BranchRoot[I]:

    target: I


@dataclass(frozen=True)
class FutureUse[I]:

    target: I


@dataclass(frozen=True)
class OutstandingEffect[I]:

    target: I


@dataclass(frozen=True)
class OutstandingSignal[I]:

    target: I


@dataclass(frozen=True)
class ExternalReobservationReason:
    pass


@dataclass(frozen=True)
class ObservationNotPreserved[O]:

    observation: O


type RetentionReason[I, B, O] = (
    ActiveBasis[B]
    | BranchRoot[I]
    | FutureUse[I]
    | OutstandingEffect[I]
    | OutstandingSignal[I]
    | ExternalReobservationReason
    | ObservationNotPreserved[O]
)


class MissingInput(Enum):
    REMOVED_OBSERVATIONS_UNDECLARED = "removed_observations_undeclared"
    RECOVERABILITY_UNKNOWN = "recoverability_unknown"


@dataclass(frozen=True)
class DematerializeWitness[I, K, W, O]:

    target: I
    recoverability: Recoverability[K, W]
    removed_observations: Sequence[O]

    def __post_init__(self) -> None:
        object.__setattr__(self, "removed_observations", tuple(self.removed_observations))


@dataclass(frozen=True)
class Dematerialize[I, K, W, O]:

    witness: DematerializeWitness[I, K, W, O]


@dataclass(frozen=True)
class Retain[I, B, O]:

    reasons: Sequence[RetentionReason[I, B, O]]

    def __post_init__(self) -> None:
        object.__setattr__(self, "reasons", tuple(self.reasons))


@dataclass(frozen=True)
class Rejected:

    missing: MissingInput


type ErasureDecision[I, B, K, W, O] = (
    Dematerialize[I, K, W, O] | Retain[I, B, O] | Rejected
)
