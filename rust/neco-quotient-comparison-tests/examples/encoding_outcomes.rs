#[path = "../support/encoding_outcomes.rs"]
mod encoding_outcomes;

use std::path::PathBuf;

use neco_quotient_encoding::canonical_bytes;

fn main() {
    let directory = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("..")
        .join("..")
        .join("comparison")
        .join("canonical-encoding");
    let cases = std::fs::read(directory.join("cases.json")).expect("cases.json is readable");
    let outcomes = encoding_outcomes::outcomes(&cases);
    let bytes = canonical_bytes(&outcomes).expect("the outcomes have canonical bytes");
    std::fs::write(directory.join("rust-outcomes.json"), bytes)
        .expect("rust-outcomes.json is writable");
}
