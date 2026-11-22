use std::collections::BTreeMap;

use neco_quotient_encoding::{
    canonical_bytes, decode_canonical, normalize_residuals, sha256_hex, CertificateWire,
    DigestScope, EncodingCondition, EncodingFailure, JsonValue, ProjectionDigestWire,
    SourceRefWire,
};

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

fn items(value: &JsonValue) -> &[JsonValue] {
    value.as_array().expect("the value is an array")
}

fn hex_of(bytes: &[u8]) -> String {
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

fn bytes_of_hex(hex: &str) -> Vec<u8> {
    let digits = hex.as_bytes();
    assert!(digits.len() % 2 == 0, "odd hex length");
    digits
        .chunks(2)
        .map(|pair| {
            let high = (pair[0] as char).to_digit(16).expect("hex digit");
            let low = (pair[1] as char).to_digit(16).expect("hex digit");
            (high * 16 + low) as u8
        })
        .collect()
}

fn tree_to_json(tree: &JsonValue) -> JsonValue {
    match tree.get("t").and_then(JsonValue::as_str) {
        Some("null") => JsonValue::Null,
        Some("true") => JsonValue::Bool(true),
        Some("false") => JsonValue::Bool(false),
        Some("string") => string(&text(field(tree, "v"))),
        Some("number") => JsonValue::Number(
            text(field(tree, "v"))
                .parse::<f64>()
                .expect("the notation is a number"),
        ),
        Some("array") => JsonValue::Array(items(field(tree, "v")).iter().map(tree_to_json).collect()),
        Some("object") => JsonValue::Object(
            items(field(tree, "v"))
                .iter()
                .map(|pair| {
                    let pair = items(pair);
                    (text(&pair[0]), tree_to_json(&pair[1]))
                })
                .collect(),
        ),
        other => panic!("unknown tree kind {other:?}"),
    }
}

fn tagged(kind: &str, value: Option<JsonValue>) -> JsonValue {
    match value {
        Some(value) => object(vec![("t", string(kind)), ("v", value)]),
        None => object(vec![("t", string(kind))]),
    }
}

fn json_to_tree(value: &JsonValue) -> JsonValue {
    match value {
        JsonValue::Null => tagged("null", None),
        JsonValue::Bool(true) => tagged("true", None),
        JsonValue::Bool(false) => tagged("false", None),
        JsonValue::Number(number) => tagged("number", Some(string(&format!("{number}")))),
        JsonValue::String(text) => tagged("string", Some(string(text))),
        JsonValue::Array(values) => tagged(
            "array",
            Some(JsonValue::Array(values.iter().map(json_to_tree).collect())),
        ),
        JsonValue::Object(fields) => tagged(
            "object",
            Some(JsonValue::Array(
                fields
                    .iter()
                    .map(|(key, child)| JsonValue::Array(vec![string(key), json_to_tree(child)]))
                    .collect(),
            )),
        ),
    }
}

fn strings_of(pairs: Vec<(&str, String)>) -> JsonValue {
    JsonValue::Object(
        pairs
            .into_iter()
            .map(|(key, value)| (key.to_string(), JsonValue::String(value)))
            .collect(),
    )
}

fn fields_json(condition: &EncodingCondition) -> JsonValue {
    match condition {
        EncodingCondition::NumberNotCanonical { path } => {
            strings_of(vec![("path", path.clone())])
        }
        EncodingCondition::DuplicateKey { path, key } => {
            strings_of(vec![("path", path.clone()), ("key", key.clone())])
        }
        EncodingCondition::NotCanonical { expected, actual } => strings_of(vec![
            ("expected", hex_of(expected)),
            ("actual", hex_of(actual)),
        ]),
        EncodingCondition::Parse { .. } => JsonValue::Object(Vec::new()),
        EncodingCondition::MissingField { field } => strings_of(vec![("field", field.to_string())]),
        EncodingCondition::UnknownField { field } => strings_of(vec![("field", field.clone())]),
        EncodingCondition::UnexpectedShape {
            field,
            expected,
            actual,
        } => strings_of(vec![
            ("field", field.to_string()),
            ("expected", expected.to_string()),
            ("actual", actual.clone()),
        ]),
        EncodingCondition::ResidualsNotNormalized { expected, actual } => strings_of(vec![
            ("expected", hex_of(expected)),
            ("actual", hex_of(actual)),
        ]),
        EncodingCondition::MessageTooLong { length, maximum } => strings_of(vec![
            ("length", length.to_string()),
            ("maximum", maximum.to_string()),
        ]),
    }
}

fn failure_json(failure: &EncodingFailure) -> JsonValue {
    object(vec![
        ("operation", string(failure.operation)),
        ("condition", string(failure.condition_name())),
        ("fields", fields_json(&failure.condition)),
        (
            "contributing",
            JsonValue::Array(failure.contributing.iter().map(failure_json).collect()),
        ),
    ])
}

fn certificate_ok(wire: &CertificateWire) -> Result<JsonValue, EncodingFailure> {
    let value = wire.to_value()?;
    let bytes = wire.canonical_bytes()?;
    let digest = wire.digest()?;
    Ok(object(vec![
        ("value", json_to_tree(&value)),
        ("bytes", string(&hex_of(&bytes))),
        ("digest", string(&digest)),
    ]))
}

fn scope_of(pair: &JsonValue) -> DigestScope {
    let pair = items(pair);
    let name = text(&pair[1]);
    match text(&pair[0]).as_str() {
        "within_runtime" => DigestScope::WithinRuntime(name),
        "cross_language" => DigestScope::CrossLanguage(name),
        kind => panic!("unknown scope kind {kind}"),
    }
}

fn wire_of(input: &JsonValue) -> CertificateWire {
    let source = field(input, "source");
    let mut digests = BTreeMap::new();
    for entry in items(field(input, "digests")) {
        let entry = items(entry);
        let body = &entry[1];
        digests.insert(
            text(&entry[0]),
            ProjectionDigestWire {
                digest: text(field(body, "digest")),
                scope: scope_of(field(body, "scope")),
            },
        );
    }
    CertificateWire {
        rule_revision: text(field(input, "rule_revision")),
        source: SourceRefWire {
            identity: text(field(source, "identity")),
            revision: text(field(source, "revision")),
        },
        coordinate: tree_to_json(field(input, "coordinate")),
        digests,
        residuals: items(field(input, "residuals"))
            .iter()
            .map(tree_to_json)
            .collect(),
        observations: tree_to_json(field(input, "observations")),
        evidence: tree_to_json(field(input, "evidence")),
    }
}

fn run(op: &str, input: &JsonValue) -> Result<JsonValue, EncodingFailure> {
    match op {
        "canonical_bytes" => {
            let bytes = canonical_bytes(&tree_to_json(input))?;
            Ok(object(vec![("bytes", string(&hex_of(&bytes)))]))
        }
        "decode_canonical" => {
            let value = decode_canonical(&bytes_of_hex(&text(field(input, "bytes"))))?;
            Ok(object(vec![("value", json_to_tree(&value))]))
        }
        "normalize_residuals" => {
            let residuals = items(field(input, "residuals"))
                .iter()
                .map(tree_to_json)
                .collect();
            let values = normalize_residuals(residuals)?;
            Ok(object(vec![(
                "values",
                JsonValue::Array(values.iter().map(json_to_tree).collect()),
            )]))
        }
        "sha256_hex" => {
            let hex = sha256_hex(&bytes_of_hex(&text(field(input, "bytes"))))?;
            Ok(object(vec![("hex", string(&hex))]))
        }
        "certificate_from_value" => {
            let wire = CertificateWire::from_value(&tree_to_json(input))?;
            certificate_ok(&wire)
        }
        "certificate_to_value" => certificate_ok(&wire_of(input)),
        other => panic!("unknown operation {other}"),
    }
}

pub fn outcomes(cases: &[u8]) -> JsonValue {
    let parsed = neco_json::parse(cases).expect("cases.json is JSON");
    JsonValue::Array(
        items(&parsed)
            .iter()
            .map(|case| {
                let name = string(&text(field(case, "name")));
                let op = text(field(case, "op"));
                match run(&op, field(case, "input")) {
                    Ok(ok) => object(vec![("name", name), ("ok", ok)]),
                    Err(failure) => object(vec![("name", name), ("failure", failure_json(&failure))]),
                }
            })
            .collect(),
    )
}
