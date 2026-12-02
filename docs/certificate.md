# 証明書

証明書は、あるリビジョンの入力について、どの座標をどの観測で区別したかを、射影ダイジェスト、残余、証拠とともに記録する形式です。観測関数族が対象間の同値関係を定める方法については、[docs/concepts.md](concepts.md) を参照してください。

## 証明書と期待値

| フィールド | 内容 |
|---|---|
| `rule_revision` | 射影ダイジェストの再計算方法を識別するリビジョン |
| `source` | 証明書が参照する入力の識別子とリビジョン |
| `coordinate` | 入力のうち証明書が対象とする位置 |
| `observations` | 対象間の区別に用いる観測 |
| `digests` | 射影の名前をキーとし、ダイジェスト文字列と比較範囲の組を値とする写像 |
| `residuals` | 照合後も区別として保持する値の集合 |
| `evidence` | 射影ダイジェストの再計算に用いる証拠 |

検証を行う呼び出し元は、以上の証明書からダイジェストと証拠を除いた 5 項目を持つ期待値 `Expected` を与えます。

## 観測

ある値から観測関数族を得る対応は `observations` の具体的な型として表現されます。状態遷移を扱う場合、入力列を $i$、状態を $s$ とし、出力列を得る観測関数 $o_i$ は $o_i(s)=\operatorname{run}(T,s,i)$ として定めます。他の型で観測を表現する場合は、その型の所有者が対応関係を指定します。

## 射影ダイジェスト

`digests` フィールドには射影ダイジェストが射影の名前をキーとする写像として記録され、各値は次の二つのフィールドを持ちます。

| フィールド | 内容 |
|---|---|
| `digest` | ダイジェスト文字列 |
| `scope` | 比較範囲 |

比較範囲には次の二種類があります。

- `WithinRuntime`: 指定した実行環境内で比較する
- `CrossLanguage`: 指定した規約を共有する実装の間で比較する

## 残余

`residuals` フィールドには、照合後も区別として保持される値が集合として記録されます。残余集合の同一性は要素の所属で決まり、公開 API では `ResidualSet` で比較します。

## 照合

証明書を $c$、期待値を $e$、証明書のリビジョンで選んだ規則の再計算を $\operatorname{recompute}$ とします。照合の処理 `admit` は、次の六つの条件が全て成り立つときに成功します。

$$
\begin{aligned}
c.\mathrm{rule\_revision} &= e.\mathrm{rule\_revision} \\
c.\mathrm{source} &= e.\mathrm{source} \\
c.\mathrm{coordinate} &= e.\mathrm{coordinate} \\
c.\mathrm{observations} &= e.\mathrm{observations} \\
c.\mathrm{digests} &= \operatorname{recompute}(c.\mathrm{source},c.\mathrm{coordinate},c.\mathrm{observations},c.\mathrm{evidence}) \\
\operatorname{same}(c.\mathrm{residuals},e.\mathrm{residuals}) &= \mathrm{true}
\end{aligned}
$$

| 条件名 | 条件 | 前提の条件 |
|---|---|---|
| `decode` | 規則のリビジョンおよびその登録 | - |
| `source` | 入力の識別子とリビジョン | - |
| `coordinate` | 座標 | `source` |
| `observations` | 観測 | `source` |
| `digest` | 射影ダイジェスト | `decode` |
| `residual` | 残余 | `source` |

照合時、前提の条件が不成立なら、その条件は未照合となり、不成立と未照合の条件はすべて `Mismatch` に入ります。六条件全てが成立した場合のみ `Checked` を返します。Rust 実装では、`Checked` が規則表から独立して証明書・期待値・再計算結果・来歴を所有します。

規則は `RuleTable` に登録されます。Lean 以外の実装では、同じリビジョンを二つ登録すると、表の構築が `DuplicateRule` を返します。

## 外部入力を取得した場合

外部入力の取得は `Resolver` が担い、証明書の `SourceRef` から内容と参照を返します。照合時は、証明書と取得結果について、参照の一致および再計算された射影ダイジェストの一致を検証します。

取得が失敗した場合、または取得した後の照合が失敗した場合は `ResolvedAdmitFailure` が返されます。どちらの場合も、入力の参照と来歴は保持されます。

## JSON 形式

証明書のハッシュ値を言語をまたいで比較するため、証明書を JSON 値で表し、共通の規則でバイト列へと変換します。

- オブジェクトのキーを UTF-8 のバイト列の順に並べる
- 構文上の空白を 0 個にする
- 一つのオブジェクトで各キーを一度だけ使う
- 復号した値を再び符号化した結果が入力と一致する
- 数を文字列で表す

### エスケープ規則

| 文字 | 表現 |
|---|---|
| `"` ( 引用符 ) | `\"` |
| `\` ( 逆斜線 ) | `\\` |
| U+0008 ( バックスペース ) | `\b` |
| U+000C ( フォームフィード ) | `\f` |
| U+000A ( 改行 ) | `\n` |
| U+000D ( 復帰 ) | `\r` |
| U+0009 ( タブ ) | `\t` |
| その他の U+0000〜U+001F | `\uXXXX` ( 小文字 4 桁 ) |
| U+0020 以上 | UTF-8 のまま |

### 正規化された例

```json
{
  "coordinate": "node-1",
  "digests": {"graph": {"digest": "abc123", "scope": {"cross_language": "sha256"}}},
  "evidence": "snapshot-data",
  "observations": ["input-a", "input-b"],
  "residuals": ["distinct-1"],
  "rule_revision": "v1",
  "source": {"identity": "doc-1", "revision": "3"}
}
```

残余は重複を除いて正規のバイト列の昇順で、射影ダイジェストは射影の名前をキーとするオブジェクトでキーを UTF-8 のバイト列の順にそれぞれ並べます。証明書のハッシュ値は、この正規形のバイト列に SHA-256 を適用した値です。

### 言語ごとの実装

符号化は、証明書の照合とは別のパッケージとして五つの言語で提供しています。正規 JSON の符号化と復号の層では、五つのパッケージが同じ関数と型を持ち、関数と型の名前は各言語の命名の慣例だけが異なります。Rust の符号化と同じ入力から、同じ正規のバイト列と同じ失敗が得られます。実装と使用例は、各パッケージの README に記載されています。

| 言語 | パッケージ | 正規のバイト列を作る関数 |
|---|---|---|
| Rust | [`neco-quotient-encoding`](../rust/neco-quotient-encoding) | `canonical_bytes` |
| Python | [`neco-quotient-encoding`](../encoding/python) | `canonical_bytes` |
| TypeScript | [`neco-quotient-encoding`](../encoding/typescript) | `canonicalBytes` |
| Java | [`neco.quotient.encoding`](../encoding/java) | `Encoding.canonicalBytes` |
| Gleam | [`neco_quotient_encoding`](../encoding/gleam) | `canonical_bytes` |

復号は各言語で `decode_canonical` に当たる関数が担い、Gleam ではモジュール `neco_quotient_encoding/canonical` にあります。五言語の結果の一致は、[`comparison/canonical-encoding`](../comparison/canonical-encoding/README.md) の共通の事例で確かめます。

### Rust での型付き復号と照合の接続

Rust の符号化パッケージは、上の五言語で共通の正規符号化層に加えて、証明書照合パッケージへ一方向に依存する型付き復号と照合の入口を備えます。利用者は領域の型を復元するトレイトを実装し、正規のバイト列から照合済みの所有値までを一貫して得られます。

- `WireCertificateCodec`: 入力参照、座標、観測、残余要素、証拠を領域の型へ復号するトレイト
- `WireCertificateField`: 復号に失敗した欄を特定する識別子
- `WireDecodeFailure`: 正規形式の失敗または各欄の復号失敗を表すエラー
- `WireAdmissionFailure`: 復号の失敗または照合の不一致の双方で来歴を保持するエラー
- `decode_certificate`: 正規形式の検査後に固定の順序で各欄を復号し、型付きの証明書を構成する関数
- `decode_and_admit`: 復号の後に照合を実行し、前段の失敗時は規則の再計算を省略して来歴付きの失敗を返す関数

`decode_and_admit` は呼び出し元が渡した `Expected` をそのまま照合に使います。外部入力の取得を伴う照合については、[外部入力を取得した場合](#外部入力を取得した場合) を参照してください。

## 関連

- 各言語の型と失敗の対応: [五言語の対応](languages.md)
- 符号化の五言語の実装: [言語ごとの実装](#言語ごとの実装)
