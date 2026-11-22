# 五言語の対応

証明書の照合には、五つの言語で共通の規約を定めています。各実装は同じ型と条件の前提を持ち、その結果は共通の試験データを用いて Lean の結果と比べます。

## 各言語の文書

| 言語 | 文書 |
|---|---|
| Rust | [`neco-quotient-certificate`](../rust/neco-quotient-certificate/README.md) |
| TypeScript | [`typescript`](../typescript/README.md) |
| Java | [`java`](../java/README.md) |
| Python | [`python`](../python/README.md) |
| Gleam | [`gleam`](../gleam/README.md) |

## 機能ごとの実装場所

証明書の照合、保持の判定、商上の適用、証明書の通信形式の正規化と復号 ( 符号化 ) は、五つの言語に実装があります。

| 言語 | 証明書の照合 | 保持の判定 | 商上の適用 |
|---|---|---|---|
| Rust | [実装](../rust/neco-quotient-certificate) | [実装](../rust/neco-quotient-retention) | [実装](../rust/neco-quotient-application) |
| TypeScript | [実装](../typescript) | [実装](../retention/typescript) | [実装](../application/typescript) |
| Java | [実装](../java) | [実装](../retention/java) | [実装](../application/java) |
| Python | [実装](../python) | [実装](../retention/python) | [実装](../application/python) |
| Gleam | [実装](../gleam) | [実装](../retention/gleam) | [実装](../application/gleam) |

符号化の実装の場所:

| 言語 | 符号化 |
|---|---|
| Rust | [実装](../rust/neco-quotient-encoding) |
| TypeScript | [実装](../encoding/typescript) |
| Java | [実装](../encoding/java) |
| Python | [実装](../encoding/python) |
| Gleam | [実装](../encoding/gleam) |

観測関数族の商、合同、双模倣、区間の判定、外部入力の解決は、Lean の定義と定理として持ちます。内容は [Lean の定義と定理](lean.md) にあります。

## 詳細

- 照合の条件と JSON 形式、符号化の言語ごとの実装: [証明書](certificate.md)
- 型と照合の条件の言語間の対応: [言語間の型対応](type-correspondence.md)
- 比較事例と Lean の結果の再生成: [`comparison/certificate-admit`](../comparison/certificate-admit/README.md)
- 保持の判定の入力と結果: [保持の判定](retention.md)
- 鍵による表と適用: [商上の適用](application.md)
