#[path = "../support/encoding_outcomes.rs"]
mod encoding_outcomes;

use std::collections::BTreeSet;

use neco_quotient_encoding::{canonical_bytes, decode_canonical, JsonValue};

const CASES: &[u8] = include_bytes!("../../../comparison/canonical-encoding/cases.json");
const RUST_OUTCOMES: &[u8] =
    include_bytes!("../../../comparison/canonical-encoding/rust-outcomes.json");

const CONDITIONS: [&str; 8] = [
    "number_not_canonical",
    "duplicate_key",
    "not_canonical",
    "parse_failed",
    "missing_field",
    "unknown_field",
    "unexpected_shape",
    "residuals_not_normalized",
];

fn field<'a>(object: &'a JsonValue, key: &str) -> &'a JsonValue {
    object
        .get(key)
        .unwrap_or_else(|| panic!("missing field {key}"))
}

fn text(value: &JsonValue) -> String {
    value.as_str().expect("the value is a string").to_string()
}

fn rows(value: &JsonValue) -> Vec<JsonValue> {
    value.as_array().expect("the value is an array").to_vec()
}

fn bytes_of_hex(hex: &str) -> Vec<u8> {
    hex.as_bytes()
        .chunks(2)
        .map(|pair| {
            let high = (pair[0] as char).to_digit(16).expect("hex digit");
            let low = (pair[1] as char).to_digit(16).expect("hex digit");
            (high * 16 + low) as u8
        })
        .collect()
}

fn collect_conditions(failure: &JsonValue, found: &mut BTreeSet<String>) {
    found.insert(text(field(failure, "condition")));
    for inner in rows(field(failure, "contributing")) {
        collect_conditions(&inner, found);
    }
}

#[test]
fn stored_outcomes_equal_crate_outcomes_byte_for_byte() {
    let computed = encoding_outcomes::outcomes(CASES);
    let bytes = canonical_bytes(&computed).expect("the outcomes have canonical bytes");
    let cases = rows(&neco_json::parse(CASES).expect("cases.json is JSON"));
    println!(
        "canonical-encoding compared={} equal={}",
        cases.len(),
        bytes == RUST_OUTCOMES
    );
    assert!(bytes == RUST_OUTCOMES);
}

#[test]
fn cases_have_unique_names_and_every_condition() {
    let cases = rows(&neco_json::parse(CASES).expect("cases.json is JSON"));
    let mut names: Vec<String> = cases.iter().map(|case| text(field(case, "name"))).collect();
    names.sort();
    names.dedup();
    assert_eq!(names.len(), cases.len());

    let outcomes = encoding_outcomes::outcomes(CASES);
    let mut found = BTreeSet::new();
    let mut successes = 0;
    for outcome in rows(&outcomes) {
        match outcome.get("failure") {
            Some(failure) => collect_conditions(failure, &mut found),
            None => successes += 1,
        }
    }
    assert!(successes > 0);
    let missing: Vec<&str> = CONDITIONS
        .iter()
        .copied()
        .filter(|name| !found.contains(*name))
        .collect();
    assert!(missing.is_empty(), "conditions never reached: {missing:?}");
}

#[test]
fn decoded_canonical_bytes_roundtrip() {
    let cases = rows(&neco_json::parse(CASES).expect("cases.json is JSON"));
    let outcomes = rows(&encoding_outcomes::outcomes(CASES));
    assert_eq!(cases.len(), outcomes.len());
    let mut checked = 0;
    for (case, outcome) in cases.iter().zip(outcomes.iter()) {
        if text(field(case, "op")) != "canonical_bytes" {
            continue;
        }
        let Some(ok) = outcome.get("ok") else {
            continue;
        };
        let bytes = bytes_of_hex(&text(field(ok, "bytes")));
        let decoded = decode_canonical(&bytes).expect("canonical bytes decode");
        let again = canonical_bytes(&decoded).expect("the decoded value has canonical bytes");
        assert!(again == bytes, "{}", text(field(case, "name")));
        checked += 1;
    }
    assert!(checked > 0);
}
