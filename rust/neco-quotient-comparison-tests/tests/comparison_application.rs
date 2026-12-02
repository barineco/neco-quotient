use neco_quotient_application::{
    apply, apply_ordered, keyed_blocks_of, ordered_blocks_of, Applied, DuplicateKey,
};
use neco_quotient_encoding::{canonical_bytes, decode_canonical, JsonValue};

const CASES: &[u8] = include_bytes!("../../../comparison/quotient-application/cases.json");
const LEAN_OUTCOMES: &[u8] =
    include_bytes!("../../../comparison/quotient-application/lean-outcomes.json");

fn field<'a>(object: &'a JsonValue, key: &str) -> &'a JsonValue {
    object
        .get(key)
        .unwrap_or_else(|| panic!("missing field {key}"))
}

fn text(value: &JsonValue) -> String {
    value.as_str().expect("the value is a string").to_string()
}

fn string(value: &str) -> JsonValue {
    JsonValue::String(value.to_string())
}

fn object(fields: Vec<(&str, JsonValue)>) -> JsonValue {
    JsonValue::Object(
        fields
            .into_iter()
            .map(|(key, value)| (key.to_string(), value))
            .collect(),
    )
}

fn rows(bytes: &[u8]) -> Vec<JsonValue> {
    decode_canonical(bytes)
        .expect("the file is in canonical form")
        .as_array()
        .expect("the root is an array")
        .to_vec()
}

fn entry_json(entry: &(String, String)) -> JsonValue {
    object(vec![("key", string(&entry.0)), ("value", string(&entry.1))])
}

fn outcome_of(row: &JsonValue) -> JsonValue {
    let entries: Vec<(String, String)> = field(row, "entries")
        .as_array()
        .expect("entries is an array")
        .iter()
        .map(|entry| (text(field(entry, "key")), text(field(entry, "value"))))
        .collect();
    let lookup = text(field(row, "lookup"));
    let name = string(&text(field(row, "name")));
    match keyed_blocks_of(entries) {
        Err(DuplicateKey(key)) => object(vec![
            ("name", name),
            (
                "construction",
                object(vec![("kind", string("duplicate")), ("key", string(&key))]),
            ),
            ("application", JsonValue::Null),
        ]),
        Ok(blocks) => {
            let applied = match apply(&blocks, &lookup) {
                Applied::Value(value) => {
                    object(vec![("kind", string("value")), ("value", string(value))])
                }
                Applied::Residual(key) => {
                    object(vec![("kind", string("residual")), ("key", string(key))])
                }
            };
            object(vec![
                ("name", name),
                (
                    "construction",
                    object(vec![
                        ("kind", string("ok")),
                        (
                            "entries",
                            JsonValue::Array(blocks.entries().iter().map(entry_json).collect()),
                        ),
                    ]),
                ),
                ("application", applied),
            ])
        }
    }
}

fn bytes_of(value: &JsonValue) -> Vec<u8> {
    canonical_bytes(value).expect("the value has canonical bytes")
}

#[test]
fn outcomes_equal_lean_outcomes() {
    let cases = rows(CASES);
    let lean = rows(LEAN_OUTCOMES);
    assert_eq!(cases.len(), lean.len());
    let differences = cases
        .iter()
        .zip(lean.iter())
        .filter(|(case, expected)| bytes_of(&outcome_of(case)) != bytes_of(expected))
        .count();
    println!(
        "quotient-application compared={} diff={}",
        cases.len(),
        differences
    );
    assert_eq!(differences, 0);
    let computed: Vec<JsonValue> = cases.iter().map(outcome_of).collect();
    assert_eq!(bytes_of(&JsonValue::Array(computed)), LEAN_OUTCOMES);
}

fn ordered_outcome_of(row: &JsonValue) -> JsonValue {
    let entries: Vec<(String, String)> = field(row, "entries")
        .as_array()
        .expect("entries is an array")
        .iter()
        .map(|entry| (text(field(entry, "key")), text(field(entry, "value"))))
        .collect();
    let lookup = text(field(row, "lookup"));
    let name = string(&text(field(row, "name")));
    match ordered_blocks_of(entries) {
        Err(DuplicateKey(key)) => object(vec![
            ("name", name),
            (
                "construction",
                object(vec![("kind", string("duplicate")), ("key", string(&key))]),
            ),
            ("application", JsonValue::Null),
        ]),
        Ok(blocks) => {
            let applied = match apply_ordered(&blocks, &lookup) {
                Applied::Value(value) => {
                    object(vec![("kind", string("value")), ("value", string(value))])
                }
                Applied::Residual(key) => {
                    object(vec![("kind", string("residual")), ("key", string(key))])
                }
            };
            object(vec![
                ("name", name),
                (
                    "construction",
                    object(vec![
                        ("kind", string("ok")),
                        (
                            "entries",
                            JsonValue::Array(blocks.entries().iter().map(entry_json).collect()),
                        ),
                    ]),
                ),
                ("application", applied),
            ])
        }
    }
}

#[test]
fn ordered_outcomes_equal_lean_outcomes() {
    let cases = rows(CASES);
    let computed: Vec<JsonValue> = cases.iter().map(ordered_outcome_of).collect();
    assert_eq!(bytes_of(&JsonValue::Array(computed)), LEAN_OUTCOMES);
}

#[test]
fn cases_have_unique_names_and_every_outcome_kind() {
    let cases = rows(CASES);
    let lean = rows(LEAN_OUTCOMES);
    let mut names: Vec<String> = cases.iter().map(|row| text(field(row, "name"))).collect();
    let lean_names = names.clone();
    names.sort();
    names.dedup();
    assert_eq!(names.len(), cases.len());
    assert_eq!(
        lean_names,
        lean.iter()
            .map(|row| text(field(row, "name")))
            .collect::<Vec<_>>()
    );
    let mut kinds: Vec<String> = lean
        .iter()
        .map(|row| {
            let construction = text(field(field(row, "construction"), "kind"));
            let application = field(row, "application");
            if application.is_null() {
                construction
            } else {
                format!("{construction}/{}", text(field(application, "kind")))
            }
        })
        .collect();
    kinds.sort();
    kinds.dedup();
    assert_eq!(kinds, vec!["duplicate", "ok/residual", "ok/value"]);
}
