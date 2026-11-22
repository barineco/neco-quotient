pub type EncodingFailure {
  EncodingFailure(
    operation: String,
    condition: EncodingCondition,
    contributing: List(EncodingFailure),
  )
}

pub type EncodingCondition {
  NumberNotCanonical(path: String)
  DuplicateKey(path: String, key: String)
  NotCanonical(expected: BitArray, actual: BitArray)
  Parse(message: String)
  MissingField(field: String)
  UnknownField(field: String)
  UnexpectedShape(field: String, expected: String, actual: String)
  ResidualsNotNormalized(expected: BitArray, actual: BitArray)
  MessageTooLong(length: Int, maximum: Int)
}

@internal
pub fn new(operation: String, condition: EncodingCondition) -> EncodingFailure {
  EncodingFailure(operation: operation, condition: condition, contributing: [])
}

@internal
pub fn wrap(operation: String, inner: EncodingFailure) -> EncodingFailure {
  EncodingFailure(
    operation: operation,
    condition: inner.condition,
    contributing: [inner],
  )
}

pub fn condition_name(failure: EncodingFailure) -> String {
  case failure.condition {
    NumberNotCanonical(..) -> "number_not_canonical"
    DuplicateKey(..) -> "duplicate_key"
    NotCanonical(..) -> "not_canonical"
    Parse(..) -> "parse_failed"
    MissingField(..) -> "missing_field"
    UnknownField(..) -> "unknown_field"
    UnexpectedShape(..) -> "unexpected_shape"
    ResidualsNotNormalized(..) -> "residuals_not_normalized"
    MessageTooLong(..) -> "message_too_long"
  }
}
