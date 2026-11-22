from dataclasses import dataclass


@dataclass(frozen=True)
class NumberNotCanonical:
    path: str


@dataclass(frozen=True)
class DuplicateKey:
    path: str
    key: str


@dataclass(frozen=True)
class NotCanonical:
    expected: bytes
    actual: bytes


@dataclass(frozen=True)
class Parse:
    message: str


@dataclass(frozen=True)
class MissingField:
    field: str


@dataclass(frozen=True)
class UnknownField:
    field: str


@dataclass(frozen=True)
class UnexpectedShape:
    field: str
    expected: str
    actual: str


@dataclass(frozen=True)
class ResidualsNotNormalized:
    expected: bytes
    actual: bytes


@dataclass(frozen=True)
class MessageTooLong:
    length: int
    maximum: int


type EncodingCondition = (
    NumberNotCanonical
    | DuplicateKey
    | NotCanonical
    | Parse
    | MissingField
    | UnknownField
    | UnexpectedShape
    | ResidualsNotNormalized
    | MessageTooLong
)


@dataclass(frozen=True)
class EncodingFailure:
    operation: str
    condition: EncodingCondition
    contributing: tuple["EncodingFailure", ...] = ()


@dataclass(frozen=True)
class Ok[T]:
    value: T


@dataclass(frozen=True)
class Err:
    failure: EncodingFailure


type EncodingResult[T] = Ok[T] | Err


def condition_name(failure: EncodingFailure) -> str:
    match failure.condition:
        case NumberNotCanonical():
            return "number_not_canonical"
        case DuplicateKey():
            return "duplicate_key"
        case NotCanonical():
            return "not_canonical"
        case Parse():
            return "parse_failed"
        case MissingField():
            return "missing_field"
        case UnknownField():
            return "unknown_field"
        case UnexpectedShape():
            return "unexpected_shape"
        case ResidualsNotNormalized():
            return "residuals_not_normalized"
        case MessageTooLong():
            return "message_too_long"


class _Raised(Exception):
    def __init__(self, failure: EncodingFailure) -> None:
        super().__init__(failure.operation)
        self.failure = failure


class _RaisedCondition(Exception):
    def __init__(self, condition: EncodingCondition) -> None:
        super().__init__(type(condition).__name__)
        self.condition = condition


def _wrap(operation: str, inner: EncodingFailure) -> EncodingFailure:
    return EncodingFailure(operation, inner.condition, (inner,))
