import gleam/bit_array
import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/int
import gleam/io
import gleam/list
import neco_quotient_application.{
  type Applied, DuplicateKey, Residual, Value, apply, entries, keyed_blocks_of,
}

type Row {
  Row(name: String, entries: List(#(String, String)), lookup: String)
}

type Construction {
  Duplicated(key: String)
  Built(entries: List(#(String, String)), applied: Applied(String, String))
}

type Outcome {
  Outcome(name: String, construction: Construction)
}

@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, Dynamic)

@external(erlang, "json", "decode")
fn json_decode(bytes: BitArray) -> Dynamic

pub fn run() -> Nil {
  outcomes_match_lean_outcomes()
}

fn read_bytes(name: String) -> BitArray {
  let assert Ok(bytes) =
    read_file("../../comparison/quotient-application/" <> name)
  let assert Ok(_) = bit_array.to_string(bytes)
  bytes
}

fn entry_decoder() -> decode.Decoder(#(String, String)) {
  use key <- decode.field("key", decode.string)
  use value <- decode.field("value", decode.string)
  decode.success(#(key, value))
}

fn row_decoder() -> decode.Decoder(Row) {
  use name <- decode.field("name", decode.string)
  use entries <- decode.field("entries", decode.list(entry_decoder()))
  use lookup <- decode.field("lookup", decode.string)
  decode.success(Row(name, entries, lookup))
}

fn applied_decoder() -> decode.Decoder(Applied(String, String)) {
  use kind <- decode.field("kind", decode.string)
  case kind {
    "value" -> {
      use value <- decode.field("value", decode.string)
      decode.success(Value(value))
    }
    _ -> {
      use key <- decode.field("key", decode.string)
      decode.success(Residual(key))
    }
  }
}

fn outcome_decoder() -> decode.Decoder(Outcome) {
  use name <- decode.field("name", decode.string)
  use kind <- decode.subfield(["construction", "kind"], decode.string)
  case kind {
    "duplicate" -> {
      use key <- decode.subfield(["construction", "key"], decode.string)
      decode.success(Outcome(name, Duplicated(key)))
    }
    _ -> {
      use entries <- decode.subfield(
        ["construction", "entries"],
        decode.list(entry_decoder()),
      )
      use applied <- decode.field("application", applied_decoder())
      decode.success(Outcome(name, Built(entries, applied)))
    }
  }
}

fn rows() -> List(Row) {
  let assert Ok(rows) =
    decode.run(
      json_decode(read_bytes("cases.json")),
      decode.list(row_decoder()),
    )
  rows
}

fn outcomes() -> List(Outcome) {
  let assert Ok(outcomes) =
    decode.run(
      json_decode(read_bytes("lean-outcomes.json")),
      decode.list(outcome_decoder()),
    )
  outcomes
}

fn outcome_of(row: Row) -> Outcome {
  case keyed_blocks_of(row.entries) {
    Error(DuplicateKey(key)) -> Outcome(row.name, Duplicated(key))
    Ok(blocks) ->
      Outcome(row.name, Built(entries(blocks), apply(blocks, row.lookup)))
  }
}

fn outcomes_match_lean_outcomes() -> Nil {
  let cases = rows()
  let lean = outcomes()
  let assert True = list.length(cases) == list.length(lean)
  let differences =
    list.zip(cases, lean)
    |> list.filter(fn(pair) {
      let #(row, expected) = pair
      outcome_of(row) != expected
    })
  io.println_error(
    "quotient-application compared="
    <> int.to_string(list.length(cases))
    <> " diff="
    <> int.to_string(list.length(differences)),
  )
  let assert [] = differences
  Nil
}
