# neco-quotient-encoding ( Python )

正規 JSON の符号化・復号と SHA-256 ハッシュ値を扱う Python のパッケージです。依存は標準ライブラリだけで、証明書のパッケージから独立しています。

## 導入

Python 3.12 以降で動作します。リポジトリの `encoding/python` ディレクトリから導入します。

```bash
pip install "git+https://github.com/barineco/neco-quotient.git#subdirectory=encoding/python"
```

## 公開 API

| 名前 | 役割 |
|---|---|
| `canonical_bytes` | JSON の値から正規のバイト列を作る |
| `decode_canonical` | バイト列を JSON として読み、正規のバイト列を作り直して入力と比べる |
| `normalize_residuals` | 残余の各要素を正規化し、正規のバイト列の昇順に並べ、重複を除く |
| `sha256_hex` | バイト列の SHA-256 を小文字の 16 進 64 文字で返す |
| `CertificateWire` | 証明書の 7 つのフィールドを持ち、値とバイト列とダイジェストへ変換する |
| `DigestScope` | ダイジェストの適用範囲を表す和 |
| `ProjectionDigestWire` | ダイジェストの文字列と適用範囲 |
| `SourceRefWire` | 対象の識別子とリビジョン |
| `JsonValue` | JSON の値を表す和 |
| `EncodingFailure` | 操作の名前、条件、内側の失敗の列 |
| `EncodingCondition` | 失敗の条件の和 |
| `condition_name` | 失敗の条件の名前を返す |
| `EncodingResult` | 成功と失敗の結果の和 |

`CertificateWire` の操作:

| 名前 | 役割 |
|---|---|
| `to_value` | JSON の値へ変換する |
| `from_value` | JSON の値から読み出す |
| `canonical_bytes` | 正規のバイト列を作る |
| `digest` | 正規のバイト列の SHA-256 を返す |

和の構成要素:

| 和 | 構成要素 |
|---|---|
| `JsonValue` | `JsonNull` |
| `JsonValue` | `JsonBool` |
| `JsonValue` | `JsonNumber` |
| `JsonValue` | `JsonString` |
| `JsonValue` | `JsonArray` |
| `JsonValue` | `JsonObject` |
| `DigestScope` | `WithinRuntime` |
| `DigestScope` | `CrossLanguage` |
| `EncodingResult` | `Ok` |
| `EncodingResult` | `Err` |

`JsonNumber` は読み込んだ表記の文字列を持ち、`JsonObject` はキーと値の対の列で順序と重複を保ちます。

失敗の条件は 9 種です。`condition_name` が返す名前を併記します。

| 条件 | 名前 |
|---|---|
| `NumberNotCanonical` | `number_not_canonical` |
| `DuplicateKey` | `duplicate_key` |
| `NotCanonical` | `not_canonical` |
| `Parse` | `parse_failed` |
| `MissingField` | `missing_field` |
| `UnknownField` | `unknown_field` |
| `UnexpectedShape` | `unexpected_shape` |
| `ResidualsNotNormalized` | `residuals_not_normalized` |
| `MessageTooLong` | `message_too_long` |

## 正規のバイト列の規則

- オブジェクトのキーは UTF-8 のバイト列の順に並べる
- 重複したキーと数値は拒否する
- 空白を置かずに書く
- 文字列のエスケープは次の 7 つと、他の U+0020 未満の文字の `\u` と小文字 4 桁とし、他の文字は UTF-8 のまま書く

| 文字 | 出力 |
|---|---|
| 引用符 | `\"` |
| 逆斜線 | `\\` |
| 後退 | `\b` |
| 改頁 | `\f` |
| 改行 | `\n` |
| 復帰 | `\r` |
| 水平タブ | `\t` |

`str.encode("utf-8")` が失敗する文字列は、対の片方だけのサロゲートを持ちます。値の文字列とオブジェクトのキーにその文字列を含む値は、`Parse` の条件 ( `parse_failed` ) の失敗として返ります。この規則が適用される関数は以下の三つです。

- `canonical_bytes`
- `normalize_residuals`
- `CertificateWire.to_value`

## 使用例

```python
from neco_quotient_encoding import (
    Err,
    JsonObject,
    JsonString,
    canonical_bytes,
    decode_canonical,
    sha256_hex,
)

value = JsonObject((("b", JsonString("2")), ("a", JsonString("1"))))
encoded = canonical_bytes(value)
if isinstance(encoded, Err):
    print(encoded.failure.operation)
else:
    print(encoded.value)  # b'{"a":"1","b":"2"}'
    print(sha256_hex(encoded.value))
    print(decode_canonical(encoded.value))
```

失敗は、`Err` の戻り値で返ります。`sha256_hex` は標準の `hashlib` で計算し、任意の長さの入力に対して常に文字列を返します。`MessageTooLong` は条件の型にだけ置かれています。

## 検査

`encoding/python` のディレクトリで、次のコマンドを実行します。

```bash
python3 -m unittest discover -s tests -v
python3 -m mypy neco_quotient_encoding
```

共通の比較は [comparison/canonical-encoding](../../comparison/canonical-encoding) の入力と Rust の結果を使います。

## ライセンス

MIT
