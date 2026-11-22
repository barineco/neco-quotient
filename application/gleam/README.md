# neco_quotient_application ( Gleam )

鍵による有限の表で商上の適用を行い、範囲外の入力には範囲外の値 ( `residual` ) を返す Gleam のパッケージです。

適用の意味は [docs/application.md](../../docs/application.md) に記載されています。Erlang ターゲットで動作し、依存は `gleam_stdlib` だけです。

## 導入

`gleam.toml` の依存設定にパッケージを追加します。

```toml
[dependencies]
neco_quotient_application = ">= 0.1.0 and < 1.0.0"
```

## 公開 API

| 名前 | 役割 |
|---|---|
| `keyed_blocks_of` | 鍵と値の組の列から表を作る。鍵が重複する場合は、最初に重複した鍵を持つ `DuplicateKey` を `Error` で返す |
| `KeyedBlocks` | 鍵が相異なる表。型は不透明型 ( `opaque` ) で、`keyed_blocks_of` だけが作る |
| `entries` | 組の列を構築時の順序で返す |
| `apply` | 鍵で表を引く。`gleam/dict` による索引を使う |
| `Applied` | 適用の結果の和。構成要素は `Value` と `Residual` |
| `DuplicateKey` | 構築の失敗。最初に重複した鍵を持つ |

## 使用例

```gleam
import neco_quotient_application.{Residual, Value, apply, keyed_blocks_of}

pub fn main() {
  let assert Ok(blocks) =
    keyed_blocks_of([#("accepted", 1), #("rejected", 2)])
  case apply(blocks, "accepted") {
    Value(value) -> value
    Residual(_) -> 0
  }
}
```

## 最初に重複した鍵

組を先頭から順に見て、それより前に同じ鍵が現れている最初の組の鍵を返します。`a, b, b, a` の列では `b` を返します。Lean の `keyedBlocksOf` と同じ規則です。

## 検査

`application/gleam` のディレクトリで、次のコマンドを実行します。

```bash
gleam format --check src test
gleam build
gleam test
gleam export hex-tarball
```

## ライセンス

MIT
