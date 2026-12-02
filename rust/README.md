# Rust workspace

neco-quotient の Rust 実装です。

## crate の選択

| 目的 | crate |
|---|---|
| 証明書を照合する | [neco-quotient-certificate](neco-quotient-certificate) |
| データの保持の要否を判定する | [neco-quotient-retention](neco-quotient-retention) |
| 証明書を正規 JSON へ符号化し、型付き復号と照合へ接続する | [neco-quotient-encoding](neco-quotient-encoding) |
| 鍵による有限の表で商上の適用を行う | [neco-quotient-application](neco-quotient-application) |

証明書照合、保持判定、符号化の三つは `#![no_std]` と `alloc` で動作します。商上の適用は既定で標準ライブラリを使い、既定機能を無効にすると `alloc` のみで動作します。証明書照合、保持判定、商上の適用の三つは外部依存ゼロで単独利用できます。符号化 crate は、型付き復号と照合を接続するため、証明書照合 crate へ一方向に依存します。

## 内部用 crate

| crate | 用途 |
|---|---|
| neco-quotient-comparison-tests | 五言語間の比較事例 ( 照合、精密化、符号化、保持判定、商上の適用 ) を比べる検査 |

## ビルドと検査

```bash
cargo build --workspace
cargo test --workspace
```

## 概念と仕様

証明書のフィールド、照合の条件、保持判定の入力と結果は [docs/](../docs) に記載されています。
