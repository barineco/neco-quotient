import { buildKeyedBlocks, indexOfKeyedBlocks } from "./model.ts";
import type { Applied, Construction, KeyedBlocks } from "./model.ts";

export function keyedBlocksOf<K, W>(entries: Iterable<readonly [K, W]>): Construction<K, W> {
  const kept: (readonly [K, W])[] = [];
  const index = new Map<K, W>();
  for (const entry of entries) {
    const [key, value] = entry;
    if (index.has(key)) {
      return { kind: "duplicate", key };
    }
    index.set(key, value);
    kept.push([key, value]);
  }
  return { kind: "built", blocks: buildKeyedBlocks(kept, index) };
}

export function apply<K, W>(blocks: KeyedBlocks<K, W>, key: K): Applied<K, W> {
  const index = indexOfKeyedBlocks(blocks);
  if (index.has(key)) {
    return { kind: "value", value: index.get(key) as W };
  }
  return { kind: "residual", key };
}
