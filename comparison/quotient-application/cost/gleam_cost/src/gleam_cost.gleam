import gleam/int
import gleam/io
import gleam/list
import neco_quotient_application.{Value, apply, keyed_blocks_of}

@external(erlang, "gleam_cost_ffi", "reductions")
fn reductions() -> Int

@external(erlang, "gleam_cost_ffi", "arguments")
fn arguments() -> List(String)

pub fn main() {
  case arguments() {
    [count_text] ->
      case int.parse(count_text) {
        Ok(count) -> {
          let spent = total_reductions(count)
          io.println(
            "{\"count\":"
            <> int.to_string(count)
            <> ",\"reductions\":"
            <> int.to_string(spent)
            <> "}",
          )
        }
        Error(Nil) -> io.println("invalid count")
      }
    _ -> io.println("usage: gleam_cost <count>")
  }
}

fn indices(from: Int, to: Int, accumulator: List(Int)) -> List(Int) {
  case to < from {
    True -> accumulator
    False -> indices(from, to - 1, [to, ..accumulator])
  }
}

fn total_reductions(count: Int) -> Int {
  let keys =
    list.map(indices(0, count - 1, []), fn(index) {
      "k" <> int.to_string(index)
    })
  let entries = list.index_map(keys, fn(key, index) { #(key, index) })
  let assert Ok(blocks) = keyed_blocks_of(entries)
  let before = reductions()
  let found =
    list.fold(keys, 0, fn(found, key) {
      case apply(blocks, key) {
        Value(_) -> found + 1
        _ -> found
      }
    })
  let after = reductions()
  let assert True = found == count
  after - before
}
