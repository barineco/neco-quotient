# neco-quotient-application

鍵による有限の表で商上の適用を行い、範囲外の入力には残余 ( `residual` ) を返す crate です。

## 公開 API

| 名前 | 役割 |
|---|---|
| `keyed_blocks_of` | 鍵と値の組の列からハッシュ索引付きの表を作る ( `std` 機能が必要 ) 。鍵が重複する場合は、最初に重複した鍵を `DuplicateKey` に入れて返す |
| `KeyedBlocks` | ハッシュ索引を持つ鍵が相異なる表 ( `std` 機能が必要 ) 。フィールドは非公開で、`keyed_blocks_of` だけが作る |
| `KeyedBlocks::entries` | 組の列を構築の時の順序で返す |
| `apply` | 鍵で表を引く。ハッシュによる索引を使い、追加のメモリ確保なしで動作する |
| `ordered_blocks_of` | 全順序を満たす鍵と値の組の列から木構造索引付きの表を作る。重複があれば最初に重複した鍵を返す |
| `OrderedBlocks` | 木構造索引を持つ鍵が相異なる表。フィールドは非公開で、構築関数だけが作る |
| `OrderedBlocks::entries` | 組の列を構築の時の順序で返す |
| `apply_ordered` | 木構造索引の表を鍵で引き、追加のメモリ確保なしで動作する |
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

鍵の要件と実行環境は、使う表の種類によって分かれます。

- `KeyedBlocks`: 等価性・ハッシュ・複製を実装した鍵を使い、標準ライブラリ有効時に利用する
- `OrderedBlocks`: 全順序・複製を実装した鍵を使い、既定機能を無効にした環境でも利用する

## 最初に重複した鍵

組を先頭から順に見て、それより前に同じ鍵が現れている最初の組の鍵を返します。`a, b, b, a` の列では `b` を返します。Lean の `keyedBlocksOf` と同じ規則です。

## 検査

```bash
cd rust && cargo test -p neco-quotient-application
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_application -- --nocapture
```

## ライセンス

MIT
