#![cfg_attr(not(feature = "std"), no_std)]

extern crate alloc;

use alloc::collections::BTreeMap;
use alloc::vec::Vec;
#[cfg(feature = "std")]
use core::hash::Hash;
#[cfg(feature = "std")]
use std::collections::HashMap;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DuplicateKey<K>(pub K);

#[cfg(feature = "std")]
#[derive(Debug, Clone)]
pub struct KeyedBlocks<K, W> {
    entries: Vec<(K, W)>,
    index: HashMap<K, usize>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OrderedBlocks<K, W> {
    entries: Vec<(K, W)>,
    index: BTreeMap<K, usize>,
}

#[derive(Debug, PartialEq, Eq)]
pub enum Applied<'a, K, W> {
    Value(&'a W),
    Residual(&'a K),
}

#[cfg(feature = "std")]
pub fn keyed_blocks_of<K: Eq + Hash + Clone, W>(
    entries: Vec<(K, W)>,
) -> Result<KeyedBlocks<K, W>, DuplicateKey<K>> {
    let mut index = HashMap::with_capacity(entries.len());
    for (position, (key, _)) in entries.iter().enumerate() {
        if index.contains_key(key) {
            return Err(DuplicateKey(key.clone()));
        }
        index.insert(key.clone(), position);
    }
    Ok(KeyedBlocks { entries, index })
}

#[cfg(feature = "std")]
pub fn apply<'a, K: Eq + Hash, W>(blocks: &'a KeyedBlocks<K, W>, key: &'a K) -> Applied<'a, K, W> {
    match blocks.index.get(key) {
        Some(&position) => Applied::Value(&blocks.entries[position].1),
        None => Applied::Residual(key),
    }
}

#[cfg(feature = "std")]
impl<K, W> KeyedBlocks<K, W> {
    pub fn entries(&self) -> &[(K, W)] {
        &self.entries
    }
}

pub fn ordered_blocks_of<K: Ord + Clone, W>(
    entries: Vec<(K, W)>,
) -> Result<OrderedBlocks<K, W>, DuplicateKey<K>> {
    let mut index = BTreeMap::new();
    for (position, (key, _)) in entries.iter().enumerate() {
        if index.contains_key(key) {
            return Err(DuplicateKey(key.clone()));
        }
        index.insert(key.clone(), position);
    }
    Ok(OrderedBlocks { entries, index })
}

pub fn apply_ordered<'a, K: Ord, W>(
    blocks: &'a OrderedBlocks<K, W>,
    key: &'a K,
) -> Applied<'a, K, W> {
    match blocks.index.get(key) {
        Some(&position) => Applied::Value(&blocks.entries[position].1),
        None => Applied::Residual(key),
    }
}

impl<K, W> OrderedBlocks<K, W> {
    pub fn entries(&self) -> &[(K, W)] {
        &self.entries
    }
}
