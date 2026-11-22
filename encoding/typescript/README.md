# neco-quotient-encoding ( TypeScript )

正規 JSON の符号化と復号、SHA-256 の 16 進表記、証明書の通信形式を扱う TypeScript の実装です。Rust の `neco-quotient-encoding` と同じ入力から同じバイト列と同じ失敗を返します。`certificate` のパッケージから独立しています。

## 導入

Node.js 24.11.0 以降で動作し、実行時には ECMAScript の標準の機能と `node:crypto` を使います。リポジトリを取得してビルドします。

```bash
git clone https://github.com/barineco/neco-quotient.git
cd neco-quotient/encoding/typescript
npm install
npm run build
```

## 公開 API

| 名前 | Rust の名前 | 役割 |
|---|---|---|
| `JsonValue` | `JsonValue` | JSON の値の和。`kind` で区別する。数値は読み込んだ表記の文字列を持ち、オブジェクトはキーと値の対の列で順序と重複を保つ |
| `canonicalBytes` | `canonical_bytes` | 値の正規のバイト列を返す |
| `decodeCanonical` | `decode_canonical` | 入力を一般の JSON として読み、正規のバイト列を作り直して入力と比べる |
| `normalizeResiduals` | `normalize_residuals` | 要素を正規化し、正規のバイト列の昇順に並べ、重複を除く |
| `sha256Hex` | `sha256_hex` | 小文字の 16 進 64 文字を返す |
| `CertificateWire` | `CertificateWire` | 証明書の 7 つのフィールドを持つクラス。変換とダイジェストのメソッドを持つ |
| `DigestScope` | `DigestScope` | ダイジェストの適用範囲の和。名前の文字列を 1 つ持つ |
| `ProjectionDigestWire` | `ProjectionDigestWire` | ダイジェストの文字列と適用範囲 |
| `SourceRefWire` | `SourceRefWire` | 入力の識別子とリビジョン |
| `EncodingFailure` | `EncodingFailure` | 操作の名前、条件、内側の失敗の列 |
| `EncodingCondition` | `EncodingCondition` | 9 種の条件の和。`kind` で区別する |
| `conditionName` | `condition_name` | 条件の名前を文字列で返す |
| `Result` | `Result` | 成功と失敗の結果の型。`ok` で区別する |

`CertificateWire` が持つ 4 つのメソッド:

- `toValue`
- `fromValue` ( 静的メソッド )
- `canonicalBytes`
- `digest`

失敗は、結果の `error` に入れて戻り値で返されます。

## 使用例

```ts
import { canonicalBytes, decodeCanonical, sha256Hex, type JsonValue } from "neco-quotient-encoding";

const value: JsonValue = {
  kind: "object",
  fields: [
    ["b", { kind: "string", value: "x" }],
    ["a", { kind: "null" }],
  ],
};

const encoded = canonicalBytes(value);
if (encoded.ok) {
  console.log(new TextDecoder().decode(encoded.value)); // {"a":null,"b":"x"}
  console.log(sha256Hex(encoded.value));
  console.log(decodeCanonical(encoded.value).ok);
}
```

## 規則

オブジェクトのキーは UTF-8 のバイト列の順に整列します。UTF-16 のコード単位の順では U+FF5E と U+10000 の順が逆になるため、整列は符号化したバイト列の比較で行います。重複したキーは条件 `duplicate_key` の失敗、数値の値は条件 `number_not_canonical` の失敗として返ります。

対の片方だけのサロゲートを含む文字列は、Rust の `String` が表せる範囲の外にある入力です。正規のバイト列の生成、残余の正規化、証明書の値への変換は、これを条件 `parse_failed` の失敗として返します。

復号の読み取りは、パッケージに含まれるパーサが担当します。入力のバイト列は UTF-8 として厳密に検査され、先頭の BOM は読み取りの失敗です。

## 検査

```bash
npm test
npm run typecheck
```

共通の比較は [comparison/canonical-encoding](../../comparison/canonical-encoding) の入力と Rust の結果を使います。

## ライセンス

MIT
