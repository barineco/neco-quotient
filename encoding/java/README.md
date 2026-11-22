# neco.quotient.encoding

正規の JSON の符号化と復号、SHA-256 の 16 進表記、証明書の通信形式を扱う Java の実装です。Rust の `neco-quotient-encoding` と同じ入力から同じバイト列と同じ失敗を返します。依存先は JDK の標準ライブラリだけで、証明書のパッケージとは独立しています。

## 導入

JDK 21 以降で動作し、JDK の標準ライブラリのみに依存します。リポジトリを取得し、ソースから JAR を作ります。

```sh
git clone https://github.com/barineco/neco-quotient.git
cd neco-quotient/encoding/java
javac -d build/classes $(find src/main -name '*.java')
jar --create --file build/neco-quotient-encoding.jar -C build/classes .
```

利用時は、作った JAR をクラスパスに加えます。

## 公開 API

パッケージは `neco.quotient.encoding` です。

| 名前 | Rust の名前 | 役割 |
|---|---|---|
| `Encoding.canonicalBytes` | `canonical_bytes` | JSON の値から正規のバイト列を作る |
| `Encoding.decodeCanonical` | `decode_canonical` | 入力を一般の JSON として読み、正規のバイト列と一致する場合に値を返す |
| `Encoding.normalizeResiduals` | `normalize_residuals` | 各要素を正規化し、正規のバイト列の昇順に並べ、重複を除く |
| `Encoding.sha256Hex` | `sha256_hex` | SHA-256 を小文字の 16 進 64 文字で返す |
| `JsonValue` | `JsonValue` | JSON の値を表す sealed インターフェース。構成要素は下の一覧 |
| `CertificateWire` | `CertificateWire` | 7 つのフィールドを持つ record。操作は下の一覧 |
| `DigestScope` | `DigestScope` | ダイジェストの適用範囲を表す sealed インターフェース。構成要素は下の一覧 |
| `ProjectionDigestWire`、`SourceRefWire` | 同じ名前 | 通信形式の record |
| `EncodingFailure` | `EncodingFailure` | 操作の名前、条件、内側の失敗の列。`conditionName` が条件の名前を返す |
| `EncodingCondition` | `EncodingCondition` | 9 種の条件を持つ sealed インターフェース |
| `Result` | | 成功と失敗を表す sealed インターフェース。構成要素は下の一覧 |

`JsonValue` の構成要素:

| 名前 | 内容 |
|---|---|
| `Null` | `null` |
| `Bool` | 真偽 |
| `Text` | 文字列 |
| `Number` | 数値。読み込んだ表記を持つ |
| `Arr` | 配列 |
| `Obj` | キーと値の対の列。順序と重複を保つ |

`CertificateWire` の操作:

| 名前 | 役割 |
|---|---|
| `toValue` | JSON の値へ変換する |
| `fromValue` | JSON の値から読み出す |
| `canonicalBytes` | 正規のバイト列を作る |
| `digest` | 正規のバイト列の SHA-256 を返す |

`DigestScope` と `Result` の構成要素:

| 型 | 構成要素 |
|---|---|
| `DigestScope` | `WithinRuntime` |
| `DigestScope` | `CrossLanguage` |
| `Result` | `Accepted` |
| `Result` | `Rejected` |

失敗は `Result.Rejected` の値で返します。結果は `switch` のパターンで区別します。

```java
import neco.quotient.encoding.Encoding;
import neco.quotient.encoding.JsonValue;
import neco.quotient.encoding.Result;

JsonValue value = new JsonValue.Obj(java.util.List.of(
        new JsonValue.Field("b", new JsonValue.Text("2")),
        new JsonValue.Field("a", new JsonValue.Text("1"))));
switch (Encoding.canonicalBytes(value)) {
    case Result.Accepted<byte[], ?> accepted -> System.out.println(new String(accepted.value()));
    case Result.Rejected<byte[], ?> rejected -> System.out.println(rejected.error());
}
```

## Java での扱い

- オブジェクトのキーは UTF-8 のバイト列の符号なし比較で整列する
- 符号化で有効な文字列となるのは対を成すサロゲートだけであり、対の片方だけのサロゲートを含む文字列 ( 値の文字列とオブジェクトのキー ) は条件 `parse_failed` の失敗として返る。対象となるメソッドは以下の三つ:
  - `Encoding.canonicalBytes`
  - `Encoding.normalizeResiduals`
  - `CertificateWire.toValue`
- `Encoding.decodeCanonical` は、入力を UTF-8 として厳密に復号し、パッケージ内のパーサで読む

## 検査

```sh
cd encoding/java
javac -Xlint:all -d build/classes $(find src -name '*.java')
java -ea -cp build/classes neco.quotient.encoding.EncodingTest
```

ビルドの生成物は、Git の管理対象から除外されています。共通の比較は [comparison/canonical-encoding](../../comparison/canonical-encoding) の 2 つのファイルを使い、2196 件の結果が Rust の結果と一致することを確かめます。利用する比較ファイルは以下の二つです。

- `cases.json`
- `rust-outcomes.json`

## ライセンス

MIT
