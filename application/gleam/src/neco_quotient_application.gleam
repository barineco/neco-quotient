import gleam/dict.{type Dict}

pub opaque type KeyedBlocks(k, w) {
  KeyedBlocks(entries: List(#(k, w)), index: Dict(k, w))
}

pub type DuplicateKey(k) {
  DuplicateKey(key: k)
}

pub type Applied(k, w) {
  Value(value: w)
  Residual(key: k)
}

pub fn keyed_blocks_of(
  entries: List(#(k, w)),
) -> Result(KeyedBlocks(k, w), DuplicateKey(k)) {
  case index_of(entries, dict.new()) {
    Ok(index) -> Ok(KeyedBlocks(entries: entries, index: index))
    Error(failure) -> Error(failure)
  }
}

fn index_of(
  entries: List(#(k, w)),
  index: Dict(k, w),
) -> Result(Dict(k, w), DuplicateKey(k)) {
  case entries {
    [] -> Ok(index)
    [#(key, value), ..rest] ->
      case dict.has_key(index, key) {
        True -> Error(DuplicateKey(key))
        False -> index_of(rest, dict.insert(index, key, value))
      }
  }
}

pub fn apply(blocks: KeyedBlocks(k, w), key: k) -> Applied(k, w) {
  case dict.get(blocks.index, key) {
    Ok(value) -> Value(value)
    Error(Nil) -> Residual(key)
  }
}

pub fn entries(blocks: KeyedBlocks(k, w)) -> List(#(k, w)) {
  blocks.entries
}
