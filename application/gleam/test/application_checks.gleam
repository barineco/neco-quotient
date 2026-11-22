import neco_quotient_application.{
  type KeyedBlocks, DuplicateKey, Residual, Value, apply, entries,
  keyed_blocks_of,
}

pub fn run() -> Nil {
  present_key_returns_its_value()
  absent_key_returns_residual_with_the_key()
  entries_keep_construction_order()
  first_duplicate_in_scan_order_is_reported()
  empty_table_returns_residual()
}

fn built(entries: List(#(String, Int))) -> KeyedBlocks(String, Int) {
  let assert Ok(blocks) = keyed_blocks_of(entries)
  blocks
}

fn present_key_returns_its_value() -> Nil {
  let blocks = built([#("a", 0), #("b", 1), #("c", 2)])
  let assert Value(1) = apply(blocks, "b")
  Nil
}

fn absent_key_returns_residual_with_the_key() -> Nil {
  let blocks = built([#("a", 0)])
  let assert Residual("z") = apply(blocks, "z")
  Nil
}

fn entries_keep_construction_order() -> Nil {
  let blocks = built([#("c", 0), #("a", 1), #("b", 2)])
  let assert [#("c", 0), #("a", 1), #("b", 2)] = entries(blocks)
  Nil
}

fn first_duplicate_in_scan_order_is_reported() -> Nil {
  let assert Error(DuplicateKey("b")) =
    keyed_blocks_of([#("a", 0), #("b", 1), #("b", 2), #("a", 3)])
  Nil
}

fn empty_table_returns_residual() -> Nil {
  let blocks = built([])
  let assert Residual("") = apply(blocks, "")
  Nil
}
