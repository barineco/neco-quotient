use std::collections::HashMap;
use std::hash::Hash;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DuplicateKey<K>(pub K);

#[derive(Debug, Clone)]
pub struct KeyedBlocks<K, W> {
    entries: Vec<(K, W)>,
    index: HashMap<K, usize>,
}

#[derive(Debug, PartialEq, Eq)]
pub enum Applied<'a, K, W> {
    Value(&'a W),
    Residual(&'a K),
}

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

pub fn apply<'a, K: Eq + Hash, W>(blocks: &'a KeyedBlocks<K, W>, key: &'a K) -> Applied<'a, K, W> {
    match blocks.index.get(key) {
        Some(&position) => Applied::Value(&blocks.entries[position].1),
        None => Applied::Residual(key),
    }
}

impl<K, W> KeyedBlocks<K, W> {
    pub fn entries(&self) -> &[(K, W)] {
        &self.entries
    }
}
