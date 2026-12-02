# neco-quotient-encoding

証明書を表す JSON 値を正規のバイト列へ変換し、同じ値から同じ SHA-256 ハッシュ値を得るための crate です。通信形式の復号ではフィールドの型と正規形を検査し、証明書照合 crate への一方向依存によって型付き復号と照合の共通入口を提供します。この crate は `#![no_std]` と `alloc` のみで動作します。

## 公開 API

| 名前 | 役割 |
|---|---|
| `canonical_bytes` | JSON 値を正規のバイト列へ変換する |
| `decode_canonical` | 正規のバイト列を JSON 値へ復号する |
| `sha256_hex` | バイト列の SHA-256 ハッシュ値を小文字の 16 進 64 文字の `Result` として返し、入力が $2^{61}-1$ バイトを超えると失敗する |
| `JsonValue` | 正規符号化の対象となる JSON 値の型 |
| `CertificateWire` | 証明書の通信形式を表す |
| `DigestScope` | 証明書照合 crate から再エクスポートされた射影ダイジェストの比較範囲 |
| `ProjectionDigestWire` | 証明書照合 crate の射影ダイジェストへの型別名 |
| `SourceRefWire` | 証明書照合 crate の文字列入力参照への型別名 |
| `normalize_residuals` | 残余の各要素を正規化し、正規のバイト列の昇順に並べて重複を除く |
| `EncodingFailure` | 操作の名前、失敗の条件、寄与した内側の失敗の列を表す |
| `EncodingCondition` | 9 種の失敗条件を表す |
| `WireCertificateField` | 型付き復号で失敗した欄を識別する |
| `WireCertificateCodec` | 利用者が領域の型ごとに各欄を復号するために実装するトレイト |
| `WireDecodeFailure` | 正規形式の失敗または各欄の復号の失敗を表す |
| `WireAdmissionFailure` | 復号の失敗と照合の不一致の双方で来歴を保持する |
| `decode_certificate` | 正規のバイト列から型付きの証明書を固定の順序で復号する |
| `decode_and_admit` | 正規のバイト列の復号と規則表による照合を一貫して実行する |

## JSON 値の符号化

```rust
use neco_quotient_encoding::{canonical_bytes, decode_canonical, sha256_hex, JsonValue};

let value = JsonValue::Object(vec![
    ("identity".into(), JsonValue::String("source-a".into())),
]);
let bytes = canonical_bytes(&value)?;
let decoded = decode_canonical(&bytes)?;

assert_eq!(decoded, value);
assert_eq!(sha256_hex(&bytes)?.len(), 64);
# Ok::<(), neco_quotient_encoding::EncodingFailure>(())
```

符号化の規則と証明書の形式は [docs/certificate.md](../../docs/certificate.md) を参照してください。

## 検査

```bash
cd rust && cargo test -p neco-quotient-encoding
cd rust && cargo test -p neco-quotient-encoding --test wire_admission
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_encoding -- --nocapture
```

## ライセンス

MIT
