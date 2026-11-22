import gleam/bit_array
import gleam/crypto
import gleam/string
import neco_quotient_encoding/failure.{type EncodingFailure}

pub fn sha256_hex(bytes: BitArray) -> Result(String, EncodingFailure) {
  Ok(
    crypto.hash(crypto.Sha256, bytes)
    |> bit_array.base16_encode
    |> string.lowercase,
  )
}
