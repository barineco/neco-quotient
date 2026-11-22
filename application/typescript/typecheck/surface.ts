import {
  apply,
  keyedBlocksOf,
  type Applied,
  type Construction,
  type KeyedBlocks,
} from "../src/index.ts";

const built: Construction<string, number> = keyedBlocksOf([["a", 1] as const]);

if (built.kind === "built") {
  const blocks: KeyedBlocks<string, number> = built.blocks;
  const applied: Applied<string, number> = apply(blocks, "a");
  const entries: readonly (readonly [string, number])[] = blocks.entries();
  void applied;
  void entries;
} else {
  const duplicated: string = built.key;
  void duplicated;
}
