export type Applied<K, W> =
  | { readonly kind: "value"; readonly value: W }
  | { readonly kind: "residual"; readonly key: K };

export type Construction<K, W> =
  | { readonly kind: "built"; readonly blocks: KeyedBlocks<K, W> }
  | { readonly kind: "duplicate"; readonly key: K };

type Build = <K, W>(
  entries: readonly (readonly [K, W])[],
  index: ReadonlyMap<K, W>,
) => KeyedBlocks<K, W>;
type IndexOf = <K, W>(blocks: KeyedBlocks<K, W>) => ReadonlyMap<K, W>;

let build: Build;
let indexOf: IndexOf;

export class KeyedBlocks<K, W> {
  readonly #entries: readonly (readonly [K, W])[];
  readonly #index: ReadonlyMap<K, W>;

  private constructor(entries: readonly (readonly [K, W])[], index: ReadonlyMap<K, W>) {
    this.#entries = entries;
    this.#index = index;
  }

  static {
    build = (entries, index) => new KeyedBlocks(entries, index);
    indexOf = (blocks) => blocks.#index;
  }

  entries(): readonly (readonly [K, W])[] {
    return this.#entries;
  }
}

export { build as buildKeyedBlocks, indexOf as indexOfKeyedBlocks };
