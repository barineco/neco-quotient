use neco_quotient_encoding::{canonical_bytes, decode_canonical, normalize_residuals, JsonValue};
use std::hint::black_box;

const CANONICAL_BYTES_ARRAY: u32 = 0;
const CANONICAL_BYTES_OBJECT: u32 = 1;
const DECODE_CANONICAL_ARRAY: u32 = 2;
const DECODE_CANONICAL_OBJECT: u32 = 3;
const NORMALIZE_RESIDUALS: u32 = 4;

fn scattered(index: u32, n: u32) -> u32 {
    ((index as u64 * 7919) % n as u64) as u32
}

fn array_value(n: u32) -> JsonValue {
    JsonValue::Array(
        (0..n)
            .map(|index| JsonValue::String(format!("v{index:06}")))
            .collect(),
    )
}

fn object_value(n: u32) -> JsonValue {
    JsonValue::Object(
        (0..n)
            .map(|index| (format!("k{:06}", scattered(index, n)), JsonValue::Null))
            .collect(),
    )
}

fn residuals(n: u32) -> Vec<JsonValue> {
    (0..n)
        .map(|index| JsonValue::String(format!("v{:06}", scattered(index, n))))
        .collect()
}

fn bytes_of(value: &JsonValue) -> Vec<u8> {
    match canonical_bytes(value) {
        Ok(bytes) => bytes,
        Err(_) => Vec::new(),
    }
}

#[no_mangle]
pub extern "C" fn run(op: u32, n: u32, k: u32, execute: u32) -> u32 {
    let mut failures = 0u32;
    match op {
        CANONICAL_BYTES_ARRAY | CANONICAL_BYTES_OBJECT => {
            let value = if op == CANONICAL_BYTES_ARRAY {
                array_value(n)
            } else {
                object_value(n)
            };
            let expected = bytes_of(&value).len();
            if expected == 0 {
                return 3;
            }
            if execute == 1 {
                for _ in 0..k {
                    match canonical_bytes(black_box(&value)) {
                        Ok(bytes) if bytes.len() == expected => {}
                        _ => failures += 1,
                    }
                }
            }
        }
        DECODE_CANONICAL_ARRAY | DECODE_CANONICAL_OBJECT => {
            let value = if op == DECODE_CANONICAL_ARRAY {
                array_value(n)
            } else {
                object_value(n)
            };
            let bytes = bytes_of(&value);
            if bytes.is_empty() {
                return 3;
            }
            if execute == 1 {
                for _ in 0..k {
                    match decode_canonical(black_box(&bytes)) {
                        Ok(JsonValue::Array(items)) if op == DECODE_CANONICAL_ARRAY && items.len() == n as usize => {}
                        Ok(JsonValue::Object(fields)) if op == DECODE_CANONICAL_OBJECT && fields.len() == n as usize => {}
                        _ => failures += 1,
                    }
                }
            }
        }
        NORMALIZE_RESIDUALS => {
            let source = residuals(n);
            let inputs: Vec<Vec<JsonValue>> = (0..k).map(|_| source.clone()).collect();
            if execute == 1 {
                for input in inputs {
                    match normalize_residuals(black_box(input)) {
                        Ok(sorted) if sorted.len() == n as usize => {}
                        _ => failures += 1,
                    }
                }
            } else {
                black_box(inputs);
            }
        }
        _ => return 4,
    }
    failures
}
