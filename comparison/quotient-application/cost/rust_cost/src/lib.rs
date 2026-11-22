use neco_quotient_application::{apply, keyed_blocks_of, Applied};
use std::hint::black_box;

#[no_mangle]
pub extern "C" fn run(n: u32, k: u32) -> u32 {
    let keys: Vec<String> = (0..n).map(|index| format!("k{index}")).collect();
    let entries: Vec<(String, u32)> = keys
        .iter()
        .enumerate()
        .map(|(index, key)| (key.clone(), index as u32))
        .collect();
    let blocks = match keyed_blocks_of(entries) {
        Ok(blocks) => blocks,
        Err(_) => return 1,
    };
    let mut found = 0u32;
    for step in 0..k {
        let index = (step as u64 * 7919 % n as u64) as usize;
        if let Applied::Value(_) = black_box(apply(black_box(&blocks), black_box(&keys[index]))) {
            found += 1;
        }
    }
    if found == k {
        0
    } else {
        2
    }
}
