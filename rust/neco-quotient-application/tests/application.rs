use neco_quotient_application::{
    apply_ordered, ordered_blocks_of, Applied, DuplicateKey,
};
#[cfg(feature = "std")]
use neco_quotient_application::{apply, keyed_blocks_of};

fn pairs(keys: &[&str]) -> Vec<(String, usize)> {
    keys.iter()
        .enumerate()
        .map(|(index, key)| (key.to_string(), index))
        .collect()
}

#[cfg(feature = "std")]
#[test]
fn present_key_returns_its_value() {
    let blocks = keyed_blocks_of(pairs(&["a", "b", "c"])).unwrap();
    let key = "b".to_string();
    assert_eq!(apply(&blocks, &key), Applied::Value(&1));
}

#[cfg(feature = "std")]
#[test]
fn absent_key_returns_residual_with_the_key() {
    let blocks = keyed_blocks_of(pairs(&["a", "b"])).unwrap();
    let key = "z".to_string();
    assert_eq!(apply(&blocks, &key), Applied::Residual(&key));
}

#[cfg(feature = "std")]
#[test]
fn entries_keep_construction_order() {
    let blocks = keyed_blocks_of(pairs(&["c", "a", "b"])).unwrap();
    let keys: Vec<&str> = blocks.entries().iter().map(|(k, _)| k.as_str()).collect();
    assert_eq!(keys, vec!["c", "a", "b"]);
}

#[cfg(feature = "std")]
#[test]
fn first_duplicate_in_scan_order_is_reported() {
    let failure = keyed_blocks_of(pairs(&["a", "b", "b", "a"])).unwrap_err();
    assert_eq!(failure, DuplicateKey("b".to_string()));
}

#[cfg(feature = "std")]
#[test]
fn empty_table_returns_residual() {
    let blocks = keyed_blocks_of(Vec::<(String, usize)>::new()).unwrap();
    let key = String::new();
    assert_eq!(apply(&blocks, &key), Applied::Residual(&key));
}

#[test]
fn ordered_present_key_returns_its_value() {
    let blocks = ordered_blocks_of(pairs(&["a", "b", "c"])).unwrap();
    let key = "b".to_string();
    assert_eq!(apply_ordered(&blocks, &key), Applied::Value(&1));
}

#[test]
fn ordered_absent_key_returns_residual_with_the_key() {
    let blocks = ordered_blocks_of(pairs(&["a", "b"])).unwrap();
    let key = "z".to_string();
    assert_eq!(apply_ordered(&blocks, &key), Applied::Residual(&key));
}

#[test]
fn ordered_entries_keep_construction_order() {
    let blocks = ordered_blocks_of(pairs(&["c", "a", "b"])).unwrap();
    let keys: Vec<&str> = blocks.entries().iter().map(|(k, _)| k.as_str()).collect();
    assert_eq!(keys, vec!["c", "a", "b"]);
}

#[test]
fn ordered_first_duplicate_in_scan_order_is_reported() {
    let failure = ordered_blocks_of(pairs(&["a", "b", "b", "a"])).unwrap_err();
    assert_eq!(failure, DuplicateKey("b".to_string()));
}

#[test]
fn ordered_empty_table_returns_residual() {
    let blocks = ordered_blocks_of(Vec::<(String, usize)>::new()).unwrap();
    let key = String::new();
    assert_eq!(apply_ordered(&blocks, &key), Applied::Residual(&key));
}
