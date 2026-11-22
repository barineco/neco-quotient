# neco-quotient-application

鍵による有限の表で商上の適用を行い、範囲外の入力には範囲外の値 ( `residual` ) を返す crate です。

## 公開 API

| 名前 | 役割 |
|---|---|
| `keyed_blocks_of` | 鍵と値の組の列から表を作る。鍵が重複する場合は、最初に重複した鍵を `DuplicateKey` に入れて返す |
| `KeyedBlocks` | 鍵が相異なる表。フィールドは非公開で、`keyed_blocks_of` だけが作る |
| `KeyedBlocks::entries` | 組の列を構築の時の順序で返す |
| `apply` | 鍵で表を引く。ハッシュによる索引を使い、追加のメモリ確保なしで動作する |
| `Applied` | 適用の結果の和 |
| `Applied::Value` | 表にある鍵の値への参照 |
| `Applied::Residual` | 表の範囲外にある鍵への参照 |
| `DuplicateKey` | 構築の失敗。最初に重複した鍵を持つ |

観測関数 ( 入力から鍵を返す関数 ) は呼び出し元が用意します。適用の意味と、各結果の成立条件は [docs/application.md](../../docs/application.md) を参照してください。

## 使用例

```rust
use neco_quotient_application::{apply, keyed_blocks_of, Applied};

fn main() {
    let blocks = keyed_blocks_of(vec![("accepted", 1), ("rejected", 2)]).unwrap();
    match apply(&blocks, &"accepted") {
        Applied::Value(value) => println!("値 {value}"),
        Applied::Residual(key) => println!("範囲の外 {key}"),
    }
}
```

鍵の型は、等価性、ハッシュ、複製のトレイトを満たす値です。

## 最初に重複した鍵

組を先頭から順に見て、それより前に同じ鍵が現れている最初の組の鍵を返します。`a, b, b, a` の列では `b` を返します。Lean の `keyedBlocksOf` と同じ規則です。

## 検査

```bash
cd rust && cargo test -p neco-quotient-application
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_application -- --nocapture
```

## ライセンス

MIT
