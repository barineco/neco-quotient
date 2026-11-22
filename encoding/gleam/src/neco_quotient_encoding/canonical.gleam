import gleam/bit_array
import gleam/int
import gleam/list
import gleam/order.{type Order}
import gleam/result
import gleam/string
import neco_quotient_encoding/failure.{
  type EncodingCondition, type EncodingFailure, DuplicateKey, NotCanonical,
  NumberNotCanonical, Parse,
}
import neco_quotient_encoding/json.{
  type JsonValue, JsonArray, JsonBool, JsonNull, JsonNumber, JsonObject,
  JsonString,
}

const max_depth = 128

pub fn canonical_bytes(value: JsonValue) -> Result(BitArray, EncodingFailure) {
  case write_canonical(value, "$", <<>>) {
    Ok(out) -> Ok(out)
    Error(condition) -> Error(failure.new("canonical_bytes", condition))
  }
}

pub fn decode_canonical(bytes: BitArray) -> Result(JsonValue, EncodingFailure) {
  case parse(bytes) {
    Error(message) ->
      Error(failure.new("decode_canonical", Parse(message: message)))
    Ok(parsed) ->
      case canonical_bytes(parsed) {
        Error(inner) -> Error(failure.wrap("decode_canonical", inner))
        Ok(expected) ->
          case expected == bytes {
            True -> Ok(parsed)
            False ->
              Error(failure.new(
                "decode_canonical",
                NotCanonical(expected: expected, actual: bytes),
              ))
          }
      }
  }
}

pub fn normalize_residuals(
  residuals: List(JsonValue),
) -> Result(List(JsonValue), EncodingFailure) {
  use keyed <- result.try(keyed_residuals(residuals, []))
  keyed
  |> list.sort(fn(left, right) { compare_bytes(left.0, right.0) })
  |> dedup_keyed([], Error(Nil))
  |> list.map(fn(pair) { pair.1 })
  |> Ok
}

fn keyed_residuals(
  residuals: List(JsonValue),
  acc: List(#(BitArray, JsonValue)),
) -> Result(List(#(BitArray, JsonValue)), EncodingFailure) {
  case residuals {
    [] -> Ok(list.reverse(acc))
    [residual, ..rest] ->
      case normalize_at(residual, "$") {
        Error(condition) -> Error(failure.new("normalize_residuals", condition))
        Ok(normalized) ->
          case canonical_bytes(normalized) {
            Error(inner) -> Error(failure.wrap("normalize_residuals", inner))
            Ok(bytes) -> keyed_residuals(rest, [#(bytes, normalized), ..acc])
          }
      }
  }
}

fn dedup_keyed(
  keyed: List(#(BitArray, JsonValue)),
  acc: List(#(BitArray, JsonValue)),
  previous: Result(BitArray, Nil),
) -> List(#(BitArray, JsonValue)) {
  case keyed {
    [] -> list.reverse(acc)
    [pair, ..rest] ->
      case previous == Ok(pair.0) {
        True -> dedup_keyed(rest, acc, previous)
        False -> dedup_keyed(rest, [pair, ..acc], Ok(pair.0))
      }
  }
}

fn compare_bytes(left: BitArray, right: BitArray) -> Order {
  case left, right {
    <<x, left_rest:bytes>>, <<y, right_rest:bytes>> ->
      case int.compare(x, y) {
        order.Eq -> compare_bytes(left_rest, right_rest)
        other -> other
      }
    <<>>, <<>> -> order.Eq
    <<>>, _ -> order.Lt
    _, _ -> order.Gt
  }
}

fn normalize_at(
  value: JsonValue,
  path: String,
) -> Result(JsonValue, EncodingCondition) {
  case value {
    JsonNull -> Ok(JsonNull)
    JsonBool(flag) -> Ok(JsonBool(flag))
    JsonString(text) -> Ok(JsonString(text))
    JsonNumber(_) -> Error(NumberNotCanonical(path: path))
    JsonArray(items) ->
      normalize_items(items, 0, path, [])
      |> result.map(JsonArray)
    JsonObject(fields) -> {
      use sorted <- result.try(sorted_fields(fields, path))
      normalize_fields(sorted, path, [])
      |> result.map(JsonObject)
    }
  }
}

fn normalize_items(
  items: List(JsonValue),
  index: Int,
  path: String,
  acc: List(JsonValue),
) -> Result(List(JsonValue), EncodingCondition) {
  case items {
    [] -> Ok(list.reverse(acc))
    [item, ..rest] ->
      case normalize_at(item, path <> "[" <> int.to_string(index) <> "]") {
        Ok(normalized) ->
          normalize_items(rest, index + 1, path, [normalized, ..acc])
        Error(condition) -> Error(condition)
      }
  }
}

fn normalize_fields(
  fields: List(#(String, JsonValue)),
  path: String,
  acc: List(#(String, JsonValue)),
) -> Result(List(#(String, JsonValue)), EncodingCondition) {
  case fields {
    [] -> Ok(list.reverse(acc))
    [#(key, child), ..rest] ->
      case normalize_at(child, path <> "." <> key) {
        Ok(normalized) ->
          normalize_fields(rest, path, [#(key, normalized), ..acc])
        Error(condition) -> Error(condition)
      }
  }
}

fn write_canonical(
  value: JsonValue,
  path: String,
  out: BitArray,
) -> Result(BitArray, EncodingCondition) {
  case value {
    JsonNull -> Ok(<<out:bits, "null":utf8>>)
    JsonBool(True) -> Ok(<<out:bits, "true":utf8>>)
    JsonBool(False) -> Ok(<<out:bits, "false":utf8>>)
    JsonNumber(_) -> Error(NumberNotCanonical(path: path))
    JsonString(text) -> Ok(write_string(text, out))
    JsonArray(items) ->
      write_items(items, 0, path, <<out:bits, "[":utf8>>)
      |> result.map(fn(written) { <<written:bits, "]":utf8>> })
    JsonObject(fields) -> {
      use sorted <- result.try(sorted_fields(fields, path))
      write_fields(sorted, True, path, <<out:bits, "{":utf8>>)
      |> result.map(fn(written) { <<written:bits, "}":utf8>> })
    }
  }
}

fn write_items(
  items: List(JsonValue),
  index: Int,
  path: String,
  out: BitArray,
) -> Result(BitArray, EncodingCondition) {
  case items {
    [] -> Ok(out)
    [item, ..rest] -> {
      let separated = case index > 0 {
        True -> <<out:bits, ",":utf8>>
        False -> out
      }
      case
        write_canonical(
          item,
          path <> "[" <> int.to_string(index) <> "]",
          separated,
        )
      {
        Ok(written) -> write_items(rest, index + 1, path, written)
        Error(condition) -> Error(condition)
      }
    }
  }
}

fn write_fields(
  fields: List(#(String, JsonValue)),
  first: Bool,
  path: String,
  out: BitArray,
) -> Result(BitArray, EncodingCondition) {
  case fields {
    [] -> Ok(out)
    [#(key, child), ..rest] -> {
      let separated = case first {
        True -> out
        False -> <<out:bits, ",":utf8>>
      }
      let named = <<write_string(key, separated):bits, ":":utf8>>
      case write_canonical(child, path <> "." <> key, named) {
        Ok(written) -> write_fields(rest, False, path, written)
        Error(condition) -> Error(condition)
      }
    }
  }
}

fn sorted_fields(
  fields: List(#(String, JsonValue)),
  path: String,
) -> Result(List(#(String, JsonValue)), EncodingCondition) {
  let sorted =
    list.sort(fields, fn(left, right) { string.compare(left.0, right.0) })
  case first_adjacent_duplicate(sorted) {
    Ok(key) -> Error(DuplicateKey(path: path, key: key))
    Error(Nil) -> Ok(sorted)
  }
}

fn first_adjacent_duplicate(
  sorted: List(#(String, JsonValue)),
) -> Result(String, Nil) {
  case sorted {
    [#(first, _), #(second, _), ..] if first == second -> Ok(first)
    [_, ..rest] -> first_adjacent_duplicate(rest)
    [] -> Error(Nil)
  }
}

fn write_string(text: String, out: BitArray) -> BitArray {
  write_string_bytes(bit_array.from_string(text), <<out:bits, 34>>)
  |> fn(written) { <<written:bits, 34>> }
}

fn write_string_bytes(bytes: BitArray, out: BitArray) -> BitArray {
  case bytes {
    <<>> -> out
    <<byte, rest:bytes>> -> write_string_bytes(rest, write_byte(byte, out))
    _ -> out
  }
}

fn write_byte(byte: Int, out: BitArray) -> BitArray {
  case byte {
    34 -> <<out:bits, "\\\"":utf8>>
    92 -> <<out:bits, "\\\\":utf8>>
    8 -> <<out:bits, "\\b":utf8>>
    12 -> <<out:bits, "\\f":utf8>>
    10 -> <<out:bits, "\\n":utf8>>
    13 -> <<out:bits, "\\r":utf8>>
    9 -> <<out:bits, "\\t":utf8>>
    control if control < 32 -> <<
      out:bits,
      "\\u00":utf8,
      { hex_digit(control / 16) },
      { hex_digit(control % 16) },
    >>
    other -> <<out:bits, other>>
  }
}

fn hex_digit(value: Int) -> Int {
  case value < 10 {
    True -> 48 + value
    False -> 87 + value
  }
}

fn parse(bytes: BitArray) -> Result(JsonValue, String) {
  case bit_array.to_string(bytes) {
    Error(_) -> Error("input is not valid UTF-8")
    Ok(_) -> {
      use #(parsed, rest) <- result.try(parse_value(bytes, 0))
      case skip_whitespace(rest) {
        <<>> -> Ok(parsed)
        _ -> Error("trailing content after the value")
      }
    }
  }
}

fn skip_whitespace(input: BitArray) -> BitArray {
  case input {
    <<32, rest:bytes>> -> skip_whitespace(rest)
    <<9, rest:bytes>> -> skip_whitespace(rest)
    <<10, rest:bytes>> -> skip_whitespace(rest)
    <<13, rest:bytes>> -> skip_whitespace(rest)
    _ -> input
  }
}

fn parse_value(
  input: BitArray,
  depth: Int,
) -> Result(#(JsonValue, BitArray), String) {
  let input = skip_whitespace(input)
  case input {
    <<"null", rest:bytes>> -> Ok(#(JsonNull, rest))
    <<"true", rest:bytes>> -> Ok(#(JsonBool(True), rest))
    <<"false", rest:bytes>> -> Ok(#(JsonBool(False), rest))
    <<"\"", rest:bytes>> ->
      parse_string(rest, <<>>)
      |> result.map(fn(parsed) { #(JsonString(parsed.0), parsed.1) })
    <<"[", rest:bytes>> ->
      case depth + 1 > max_depth {
        True -> Error("nesting is too deep")
        False -> parse_array_start(rest, depth + 1)
      }
    <<"{", rest:bytes>> ->
      case depth + 1 > max_depth {
        True -> Error("nesting is too deep")
        False -> parse_object_start(rest, depth + 1)
      }
    <<"-", _:bytes>> -> parse_number(input)
    <<digit, _:bytes>> if digit >= 48 && digit <= 57 -> parse_number(input)
    <<>> -> Error("unexpected end of input")
    _ -> Error("unexpected character")
  }
}

fn parse_array_start(
  input: BitArray,
  depth: Int,
) -> Result(#(JsonValue, BitArray), String) {
  case skip_whitespace(input) {
    <<"]", rest:bytes>> -> Ok(#(JsonArray([]), rest))
    other -> parse_array_items(other, depth, [])
  }
}

fn parse_array_items(
  input: BitArray,
  depth: Int,
  acc: List(JsonValue),
) -> Result(#(JsonValue, BitArray), String) {
  case parse_value(input, depth) {
    Error(message) -> Error(message)
    Ok(#(item, rest)) ->
      case skip_whitespace(rest) {
        <<",", after:bytes>> -> parse_array_items(after, depth, [item, ..acc])
        <<"]", after:bytes>> ->
          Ok(#(JsonArray(list.reverse([item, ..acc])), after))
        <<>> -> Error("unexpected end of input")
        _ -> Error("unexpected character in array")
      }
  }
}

fn parse_object_start(
  input: BitArray,
  depth: Int,
) -> Result(#(JsonValue, BitArray), String) {
  case skip_whitespace(input) {
    <<"}", rest:bytes>> -> Ok(#(JsonObject([]), rest))
    other -> parse_object_fields(other, depth, [])
  }
}

fn parse_object_fields(
  input: BitArray,
  depth: Int,
  acc: List(#(String, JsonValue)),
) -> Result(#(JsonValue, BitArray), String) {
  case skip_whitespace(input) {
    <<"\"", after_quote:bytes>> ->
      case parse_string(after_quote, <<>>) {
        Error(message) -> Error(message)
        Ok(#(key, after_key)) ->
          case skip_whitespace(after_key) {
            <<":", after_colon:bytes>> ->
              case parse_value(after_colon, depth) {
                Error(message) -> Error(message)
                Ok(#(child, rest)) ->
                  case skip_whitespace(rest) {
                    <<",", after:bytes>> ->
                      parse_object_fields(after, depth, [#(key, child), ..acc])
                    <<"}", after:bytes>> ->
                      Ok(#(
                        JsonObject(list.reverse([#(key, child), ..acc])),
                        after,
                      ))
                    <<>> -> Error("unexpected end of input")
                    _ -> Error("unexpected character in object")
                  }
              }
            <<>> -> Error("unexpected end of input")
            _ -> Error("expected a colon after the key")
          }
      }
    <<>> -> Error("unexpected end of input")
    _ -> Error("expected a string key")
  }
}

fn parse_string(
  input: BitArray,
  acc: BitArray,
) -> Result(#(String, BitArray), String) {
  case input {
    <<"\"", rest:bytes>> ->
      case bit_array.to_string(acc) {
        Ok(text) -> Ok(#(text, rest))
        Error(_) -> Error("string is not valid UTF-8")
      }
    <<"\\", rest:bytes>> ->
      case parse_escape(rest, acc) {
        Ok(#(extended, after)) -> parse_string(after, extended)
        Error(message) -> Error(message)
      }
    <<byte, _:bytes>> if byte < 32 -> Error("control character in string")
    <<byte, rest:bytes>> -> parse_string(rest, <<acc:bits, byte>>)
    _ -> Error("unterminated string")
  }
}

fn parse_escape(
  input: BitArray,
  acc: BitArray,
) -> Result(#(BitArray, BitArray), String) {
  case input {
    <<"\"", rest:bytes>> -> Ok(#(<<acc:bits, 34>>, rest))
    <<"\\", rest:bytes>> -> Ok(#(<<acc:bits, 92>>, rest))
    <<"/", rest:bytes>> -> Ok(#(<<acc:bits, 47>>, rest))
    <<"b", rest:bytes>> -> Ok(#(<<acc:bits, 8>>, rest))
    <<"f", rest:bytes>> -> Ok(#(<<acc:bits, 12>>, rest))
    <<"n", rest:bytes>> -> Ok(#(<<acc:bits, 10>>, rest))
    <<"r", rest:bytes>> -> Ok(#(<<acc:bits, 13>>, rest))
    <<"t", rest:bytes>> -> Ok(#(<<acc:bits, 9>>, rest))
    <<"u", rest:bytes>> -> parse_unicode_escape(rest, acc)
    _ -> Error("invalid escape")
  }
}

fn parse_unicode_escape(
  input: BitArray,
  acc: BitArray,
) -> Result(#(BitArray, BitArray), String) {
  use #(high, rest) <- result.try(parse_hex4(input))
  case high {
    _ if high >= 0xD800 && high <= 0xDBFF ->
      case rest {
        <<"\\u", after_marker:bytes>> -> {
          use #(low, after) <- result.try(parse_hex4(after_marker))
          case low >= 0xDC00 && low <= 0xDFFF {
            True ->
              push_codepoint(
                { high - 0xD800 } * 0x400 + { low - 0xDC00 } + 0x10000,
                acc,
                after,
              )
            False -> Error("invalid unicode escape")
          }
        }
        _ -> Error("invalid unicode escape")
      }
    _ if high >= 0xDC00 && high <= 0xDFFF -> Error("invalid unicode escape")
    _ -> push_codepoint(high, acc, rest)
  }
}

fn push_codepoint(
  scalar: Int,
  acc: BitArray,
  rest: BitArray,
) -> Result(#(BitArray, BitArray), String) {
  case string.utf_codepoint(scalar) {
    Ok(codepoint) -> Ok(#(<<acc:bits, codepoint:utf8_codepoint>>, rest))
    Error(_) -> Error("invalid unicode escape")
  }
}

fn parse_hex4(input: BitArray) -> Result(#(Int, BitArray), String) {
  case input {
    <<a, b, c, d, rest:bytes>> ->
      case hex_value(a), hex_value(b), hex_value(c), hex_value(d) {
        Ok(first), Ok(second), Ok(third), Ok(fourth) ->
          Ok(#(first * 4096 + second * 256 + third * 16 + fourth, rest))
        _, _, _, _ -> Error("invalid unicode escape")
      }
    _ -> Error("invalid unicode escape")
  }
}

fn hex_value(byte: Int) -> Result(Int, Nil) {
  case byte {
    _ if byte >= 48 && byte <= 57 -> Ok(byte - 48)
    _ if byte >= 97 && byte <= 102 -> Ok(byte - 87)
    _ if byte >= 65 && byte <= 70 -> Ok(byte - 55)
    _ -> Error(Nil)
  }
}

fn parse_number(input: BitArray) -> Result(#(JsonValue, BitArray), String) {
  let #(sign, after_sign) = case input {
    <<"-", rest:bytes>> -> #(<<"-":utf8>>, rest)
    _ -> #(<<>>, input)
  }
  use #(integer, after_integer) <- result.try(case after_sign {
    <<"0", rest:bytes>> -> Ok(#(<<sign:bits, "0":utf8>>, rest))
    <<digit, rest:bytes>> if digit >= 49 && digit <= 57 -> {
      let #(digits, after) = take_digits(rest, <<sign:bits, digit>>)
      Ok(#(digits, after))
    }
    _ -> Error("invalid number")
  })
  use #(fraction, after_fraction) <- result.try(case after_integer {
    <<".", rest:bytes>> -> {
      let #(digits, after) = take_digits(rest, <<integer:bits, ".":utf8>>)
      case bit_array.byte_size(digits) > bit_array.byte_size(integer) + 1 {
        True -> Ok(#(digits, after))
        False -> Error("invalid number")
      }
    }
    _ -> Ok(#(integer, after_integer))
  })
  use #(notation, after_notation) <- result.try(case after_fraction {
    <<"e", rest:bytes>> -> parse_exponent(fraction, "e", rest)
    <<"E", rest:bytes>> -> parse_exponent(fraction, "E", rest)
    _ -> Ok(#(fraction, after_fraction))
  })
  case bit_array.to_string(notation) {
    Ok(text) -> Ok(#(JsonNumber(notation: text), after_notation))
    Error(_) -> Error("invalid number")
  }
}

fn parse_exponent(
  mantissa: BitArray,
  marker: String,
  input: BitArray,
) -> Result(#(BitArray, BitArray), String) {
  let #(signed, after_sign) = case input {
    <<"+", rest:bytes>> -> #(<<mantissa:bits, marker:utf8, "+":utf8>>, rest)
    <<"-", rest:bytes>> -> #(<<mantissa:bits, marker:utf8, "-":utf8>>, rest)
    _ -> #(<<mantissa:bits, marker:utf8>>, input)
  }
  let #(digits, after) = take_digits(after_sign, signed)
  case bit_array.byte_size(digits) > bit_array.byte_size(signed) {
    True -> Ok(#(digits, after))
    False -> Error("invalid number")
  }
}

fn take_digits(input: BitArray, acc: BitArray) -> #(BitArray, BitArray) {
  case input {
    <<digit, rest:bytes>> if digit >= 48 && digit <= 57 ->
      take_digits(rest, <<acc:bits, digit>>)
    _ -> #(acc, input)
  }
}
