# neco-quotient-application ( Python )

鍵による有限の表で商上の適用を行い、範囲外の入力には範囲外の値 ( `residual` ) を返す Python のパッケージです。

適用の意味は [docs/application.md](../../docs/application.md) に記載されています。

## 導入

Python 3.14 以降で動作し、標準ライブラリのみに依存します。リポジトリの `application/python` ディレクトリから導入します。

```bash
pip install "git+https://github.com/barineco/neco-quotient.git#subdirectory=application/python"
```

## 公開 API

| 名前 | 役割 |
|---|---|
| `keyed_blocks_of` | 鍵と値の組の列から表を作る。鍵が重複する場合は、最初に重複した鍵を持つ `DuplicateKey` を返す |
| `KeyedBlocks` | 鍵が相異なる表。`entries()` で組の列を構築時の順序で返す |
| `apply` | 鍵で表を引く。ハッシュによる索引を使う |
| `Applied` | 適用の結果の和 |
| `Value` | 表にある鍵の値を持つ |
| `Residual` | 表に無い鍵を持つ |
| `DuplicateKey` | 構築の失敗。最初に重複した鍵を持つ |

鍵はハッシュ可能な値です。`KeyedBlocks` は `keyed_blocks_of` から得る値だけを使います。

## 使用例

```python
from neco_quotient_application import DuplicateKey, Value, apply, keyed_blocks_of

built = keyed_blocks_of([("accepted", 1), ("rejected", 2)])
if not isinstance(built, DuplicateKey):
    applied = apply(built, "accepted")
    if isinstance(applied, Value):
        print("値", applied.value)
```

## 最初に重複した鍵

組を先頭から順に見て、それより前に同じ鍵が現れている最初の組の鍵を返します。`a, b, b, a` の列では `b` を返します。Lean の `keyedBlocksOf` と同じ規則です。

## 検査

`application/python` のディレクトリで、次のコマンドを実行します。

```bash
python3 -m unittest discover -s tests -v
python3 -m mypy neco_quotient_application
```

## ライセンス

MIT
