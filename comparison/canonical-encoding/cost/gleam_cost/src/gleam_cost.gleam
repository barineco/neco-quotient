import gleam/int
import gleam/io
import gleam/list
import gleam/string
import neco_quotient_encoding/canonical.{
  canonical_bytes, decode_canonical, normalize_residuals,
}
import neco_quotient_encoding/json.{
  type JsonValue, JsonArray, JsonNull, JsonObject, JsonString,
}

@external(erlang, "gleam_cost_ffi", "reductions")
fn reductions() -> Int

@external(erlang, "gleam_cost_ffi", "settle")
fn settle() -> Nil

@external(erlang, "gleam_cost_ffi", "arguments")
fn arguments() -> List(String)

pub fn main() {
  case arguments() {
    [operation, count_text, calls_text] ->
      case int.parse(count_text), int.parse(calls_text) {
        Ok(count), Ok(calls) -> {
          let spent = total_reductions(operation, count, calls)
          io.println(
            "{\"operation\":\""
            <> operation
            <> "\",\"count\":"
            <> int.to_string(count)
            <> ",\"reductions\":"
            <> int.to_string(spent)
            <> "}",
          )
        }
        _, _ -> io.println("invalid count")
      }
    _ -> io.println("usage: gleam_cost <operation> <count> <calls>")
  }
}

fn indices(from: Int, to: Int, accumulator: List(Int)) -> List(Int) {
  case to < from {
    True -> accumulator
    False -> indices(from, to - 1, [to, ..accumulator])
  }
}

fn pad(index: Int) -> String {
  string.pad_start(int.to_string(index), 6, "0")
}

fn scattered(index: Int, count: Int) -> Int {
  index * 7919 % count
}

fn array_value(count: Int) -> JsonValue {
  indices(0, count - 1, [])
  |> list.map(fn(index) { JsonString("v" <> pad(index)) })
  |> JsonArray
}

fn object_value(count: Int) -> JsonValue {
  indices(0, count - 1, [])
  |> list.map(fn(index) { #("k" <> pad(scattered(index, count)), JsonNull) })
  |> JsonObject
}

fn residual_values(count: Int) -> List(JsonValue) {
  indices(0, count - 1, [])
  |> list.map(fn(index) { JsonString("v" <> pad(scattered(index, count))) })
}

fn bytes_of(value: JsonValue) -> BitArray {
  let assert Ok(bytes) = canonical_bytes(value)
  bytes
}

fn total_reductions(operation: String, count: Int, calls: Int) -> Int {
  let array = array_value(count)
  let object = object_value(count)
  let residuals = residual_values(count)
  let array_bytes = bytes_of(array)
  let object_bytes = bytes_of(object)
  let run = fn() -> Bool {
    case operation {
      "canonical_bytes_array" -> is_ok(canonical_bytes(array))
      "canonical_bytes_object" -> is_ok(canonical_bytes(object))
      "decode_canonical_array" -> is_ok(decode_canonical(array_bytes))
      "decode_canonical_object" -> is_ok(decode_canonical(object_bytes))
      "normalize_residuals" ->
        case normalize_residuals(residuals) {
          Ok(sorted) -> list.length(sorted) == count
          Error(_) -> False
        }
      _ -> False
    }
  }
  let assert True = run()
  settle()
  let before = reductions()
  let succeeded =
    list.fold(indices(1, calls, []), 0, fn(found, _) {
      case run() {
        True -> found + 1
        False -> found
      }
    })
  let after = reductions()
  let assert True = succeeded == calls
  after - before
}

fn is_ok(result: Result(a, b)) -> Bool {
  case result {
    Ok(_) -> True
    Error(_) -> False
  }
}
