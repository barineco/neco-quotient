# neco_quotient_encoding ( Gleam )

証明書の正規のバイト列を作り、JSON の値へ復号し、SHA-256 の値を返す Gleam の実装です。正規 JSON の符号化と復号の層では Rust の `neco-quotient-encoding` と同じ関数と型を持ち、同じ入力から同じバイト列と同じ失敗が得られます。

実行時は `gleam_stdlib` と `gleam_crypto` に依存します。証明書のパッケージ `neco_quotient_certificate` からは独立しています。

正規のバイト列の規則:

- オブジェクトのキーの順序: UTF-8 のバイト列の順
- 重複したキー: 拒否
- 数値: 拒否
- 空白: なし
- 文字列のエスケープ: 次の表の 7 つと、他の U+0020 未満の文字の `\u` と小文字 4 桁。他の文字は UTF-8 のまま

| 文字 | 出力 |
|---|---|
| 引用符 | `\"` |
| 逆斜線 | `\\` |
| 後退 | `\b` |
| 改頁 | `\f` |
| 改行 | `\n` |
| 復帰 | `\r` |
| 水平タブ | `\t` |

## 導入

Erlang ターゲットで動作し、`gleam_stdlib` と `gleam_crypto` に依存します。リポジトリの `encoding/gleam` ディレクトリを依存に指定します。

```toml
[dependencies]
neco_quotient_encoding = { path = "../neco-quotient/encoding/gleam" }
```

## 公開 API

モジュールごとに、名前と役割と Rust の名前を示します。

`neco_quotient_encoding/json`

| 名前 | 役割 | Rust の名前 |
|---|---|---|
| `JsonValue` | `null`、真偽、文字列、数値 ( 読み込んだ表記の文字列を持つ ) 、配列、オブジェクト ( キーと値の対の列。順序と重複を保つ ) | `JsonValue` |

`neco_quotient_encoding/canonical`

| 名前 | 役割 | Rust の名前 |
|---|---|---|
| `canonical_bytes` | 正規のバイト列か失敗を返す | `canonical_bytes` |
| `decode_canonical` | 入力を一般の JSON として読み、正規のバイト列を作り直して入力と比べる | `decode_canonical` |
| `normalize_residuals` | 各要素を正規化し、正規のバイト列の辞書順に並べ、同じバイト列の要素を 1 つにする | `normalize_residuals` |

`neco_quotient_encoding/digest`

| 名前 | 役割 | Rust の名前 |
|---|---|---|
| `sha256_hex` | 小文字の 16 進 64 文字の SHA-256 | `sha256_hex` |

`neco_quotient_encoding/certificate`

| 名前 | 役割 | Rust の名前 |
|---|---|---|
| `CertificateWire` | 証明書の 7 つのフィールドを持つ型 | 同じ名前 |
| `SourceRefWire` | 対象の識別子とリビジョン | 同じ名前 |
| `ProjectionDigestWire` | ダイジェストの文字列と適用範囲 | 同じ名前 |
| `DigestScope` | ダイジェストの適用範囲を表す型。構成要素は下の一覧 | 同じ名前 |
| `to_value` | `CertificateWire` から JSON の値への変換 | Rust の同名メソッドに対応 |
| `from_value` | JSON の値から `CertificateWire` への変換 | Rust の同名メソッドに対応 |
| `canonical_bytes` | 正規のバイト列への変換 | Rust の同名メソッドに対応 |
| `digest` | 正規のバイト列のダイジェスト | Rust の同名メソッドに対応 |

`neco_quotient_encoding/failure`

| 名前 | 役割 | Rust の名前 |
|---|---|---|
| `EncodingFailure` | 操作の名前、条件、内側の失敗の列を持つ失敗の値 | 同じ名前 |
| `EncodingCondition` | 9 種の条件 | 同じ名前 |
| `condition_name` | 条件の名前を返す | 同じ名前 |

`DigestScope` の構成要素:

- `WithinRuntime`
- `CrossLanguage`

失敗は `Result` の `Error` で返します。復号の読み取りはパッケージ内のパーサで行い、重複した項目名と数値を値として保ち、入れ子は 128 段までです。

`digests` の型:

```gleam
Dict(String, ProjectionDigestWire)
```

型は `gleam/dict` の `Dict` で、書き出す時は名前を UTF-8 のバイト列の順に並べます。

項目名の整列は `string.compare` で行います。対象のターゲットは Erlang で、この比較は文字列のバイト列の順であり、UTF-8 の順と一致します。

## 使用例

```gleam
import gleam/dict
import gleam/io
import neco_quotient_encoding/certificate.{
  CertificateWire, ProjectionDigestWire, SourceRefWire, WithinRuntime,
}
import neco_quotient_encoding/failure
import neco_quotient_encoding/json.{JsonNull, JsonString}

pub fn main() {
  let wire =
    CertificateWire(
      rule_revision: "rule-r1",
      source: SourceRefWire(identity: "source-a", revision: "rev-1"),
      coordinate: JsonString("a"),
      digests: dict.from_list([
        #(
          "graph",
          ProjectionDigestWire(digest: "0", scope: WithinRuntime("gleam")),
        ),
      ]),
      residuals: [],
      observations: JsonNull,
      evidence: JsonNull,
    )
  case certificate.digest(wire) {
    Ok(hex) -> io.println(hex)
    Error(failure) -> io.println(failure.condition_name(failure))
  }
}
```

## 検査

`encoding/gleam` のディレクトリで、次のコマンドを実行します。

```sh
gleam test
gleam format --check src test
gleam build
```

コマンド `gleam test` は、正規 JSON の符号化と復号について Rust のクレートと同じ命題の検査と、[comparison/canonical-encoding](../../comparison/canonical-encoding) の全件の比較を実行します。比較の入力と期待値に使う 2 つのファイル:

- `cases.json` ( 入力 )
- `rust-outcomes.json` ( 期待値 )

テストが使う関数:

- 入力ファイルの読み込み: Erlang の `file:read_file` ( 下の外部関数の宣言 )
- 値の読み取り: パッケージの `decode_canonical`

```gleam
@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, Dynamic)
```

## ライセンス

MIT
