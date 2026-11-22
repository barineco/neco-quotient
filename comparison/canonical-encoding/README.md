# 正規の符号化の共通の比較

このディレクトリでは、正規の符号化の結果を比べるための共通の事例を扱います。同じ事例を符号化の関数に渡し、正規のバイト列、復号した値、失敗の条件とフィールドが Rust の結果と一致することを確かめます。

## ファイル

| ファイル | 内容 |
|---|---|
| `generate.py` | 入力の集合を規則から列挙し、`cases.json` を書く生成スクリプト |
| `cases.json` | 生成した入力。2196 件の事例 |
| `rust-outcomes.json` | 各事例に Rust の `neco-quotient-encoding` の公開の関数を適用した結果。期待値はこのファイルだけ |

## 入力の生成規則

スクリプト `generate.py` は Python の標準ライブラリだけで入力を規則から決定的に列挙し、2 回実行すると同じバイト列を出力します。

| 操作 | 件数 | 入力の集合 |
|---|---|---|
| `canonical_bytes` | 218 | 下の一覧 1 |
| `decode_canonical` | 1859 | 上の成功のバイト列の全て ( 往復 ) と、それぞれに 1 つの変異を加えたバイト列。固定の形の不正な入力 18 件 |
| `normalize_residuals` | 68 | 5 要素から 3 つを選ぶ全ての並びと、重複を加えた列、空の列、数値を含む要素、重複した項目名 |
| `sha256_hex` | 10 | 長さ 0、1、55、56、63、64、65、119、120、1000 のバイト列 ( $i$ 番目のバイトは $i$ を 251 で割った余り ) |
| `certificate_from_value` | 34 | 下の一覧 2 |
| `certificate_to_value` | 7 | 下の一覧 3 |

一覧 1 ( `canonical_bytes` の入力 ) :

- U+0000 から U+007F の各 1 文字の文字列と、U+0080 から U+10FFFF の代表の 9 文字
- 項目名の順序が、符号化したバイト列の比較と UTF-16 の比較で分かれる組 ( U+FF5E と U+10000 ) を含む項目名の集合と、空の項目名を含む集合の全ての並び
- 入れ子 3 段
- 空の配列と空のオブジェクト、`null`、真偽
- 重複した項目名
- 値の各位置の数値

一覧 2 ( `certificate_from_value` の入力 ) :

- 有効な値
- フィールドを 1 つ欠いた値、未知のフィールドを加えた値、各フィールドの形を変えた値
- 適用範囲 ( `scope` ) 、ダイジェストの表、残余 ( `residuals` ) の不正
- JSON を持つ各フィールドの数値
- フィールドの順序の入れ替え

一覧 3 ( `certificate_to_value` の入力 ) :

- 有効な値
- ダイジェストの表と残余の順序や重複の変更
- 座標 ( `coordinate` ) の数値
- 適用範囲の種類だけが違う 2 つの値

`decode_canonical` の変異は以下のとおりで、当てはまる入力にだけ加えます。

- 先頭の空白、末尾の空白、最初の `:` か `,` の後の空白
- 最初の 2 つのフィールドの入れ替え
- 文字列の中の最初の ASCII の英字を `\u00XX` のエスケープに替える
- `/` を `\/` に替える
- `\u00XX` の 16 進を大文字に替える
- 最初のフィールドの重複
- 文字列の値を数値 `1` に替える
- 末尾の 1 バイトの切り落とし
- 末尾への `x` と `{}` の追加
- 先頭への BOM の追加

固定の形の不正な入力は以下の 5 種類 ( 計 18 件 ) です。

- 空のバイト列と不正な UTF-8
- 片方だけのサロゲートのエスケープ ( 2 件 ) と、対になったサロゲートのエスケープ
- 文字列の中の生の制御文字
- 綴りの誤りと末尾の余分なコンマと数値の表記の誤り ( 9 件。下の表 )
- 入れ子の深さ 129 の配列、オブジェクト、配列とオブジェクトの交互 ( 3 件。上限の 128 を 1 段超える )

| 分類 | バイト列 |
|---|---|
| 綴りの誤り | `nul` |
| 綴りの誤り | `True` |
| 末尾の余分なコンマ | `[1,]` |
| 末尾の余分なコンマ | `{"a":1,}` |
| 数値の表記 | `01` |
| 数値の表記 | `1.` |
| 数値の表記 | `-` |
| 数値の表記 | `+1` |
| 数値の表記 | `NaN` |

## 入力と結果の形

配列 `cases.json` は事例の配列で、各事例は 3 つのフィールドを持ちます。

- `name` ( 全件で相異なる )
- `op`
- `input`

JSON の値は木の形で書きます。数値は読み込んだ表記の文字列を持ち、オブジェクトは項目名と値の対の列で順序と重複を保ちます。バイト列は小文字の 16 進の文字列で書きます。木の形式:

```text
null     {"t":"null"}
true     {"t":"true"}
false    {"t":"false"}
文字列   {"t":"string","v":文字列}
数値     {"t":"number","v":表記の文字列}
配列     {"t":"array","v":[木,...]}
オブジェクト {"t":"object","v":[[項目名,木],...]}
```

操作ごとの `input` の形式:

```text
canonical_bytes          木
decode_canonical         {"bytes":16 進}
normalize_residuals      {"residuals":[木,...]}
sha256_hex               {"bytes":16 進}
certificate_from_value   木 ( CertificateWire::from_value に渡す値 )
certificate_to_value     {"rule_revision":文字列,
                          "source":{"identity":文字列,"revision":文字列},
                          "coordinate":木,
                          "digests":[[名前,{"digest":文字列,"scope":[種類,文字列]}],...],
                          "residuals":[木,...],
                          "observations":木,
                          "evidence":木}
```

操作 `certificate_to_value` では、ダイジェストの列を順に連想配列へ入れ、種類に次のどちらかを書きます。

- `within_runtime`
- `cross_language`

結果は事例と同じ順の配列で、成功は `{"name":名前,"ok":値}`、失敗は `{"name":名前,"failure":F}` の形で書きます。`ok` の値:

```text
canonical_bytes          {"bytes":16 進}
decode_canonical         {"value":木}
normalize_residuals      {"values":[木,...]}
sha256_hex               {"hex":文字列}
certificate_from_value   {"value":to_value の結果の木,"bytes":正規のバイト列の 16 進,"digest":ダイジェストの文字列}
certificate_to_value     同上
```

証明書の 2 つの操作で、次のどれかが失敗した場合は、その失敗を `failure` に書きます。

- `from_value`
- `to_value`
- `canonical_bytes`
- `digest`

失敗 `F` の形式:

```text
{"operation":操作の名前,"condition":条件の名前,"fields":{フィールド名:値},"contributing":[F,...]}
```

`fields` は条件のフィールドを全て持ち、文字列のフィールドは文字列、バイト列のフィールドは 16 進の文字列、整数のフィールドは 10 進の文字列で書きます。条件 `parse_failed` は、失敗の文面を比較の対象から外すため、`fields` が空のオブジェクトです。

条件の名前の 9 種:

- `number_not_canonical`
- `duplicate_key`
- `not_canonical`
- `parse_failed`
- `missing_field`
- `unknown_field`
- `unexpected_shape`
- `residuals_not_normalized`
- `message_too_long`

条件 `message_too_long` は入力の長さの上限を超えるバイト列を要するので、入力の集合は残りの 8 種の条件で構成されます。

## 再生成

入力を作り直すには、リポジトリのルートで次のコマンドを実行します。

```bash
python3 comparison/canonical-encoding/generate.py
```

Rust の結果を作り直すには、リポジトリのルートで次のコマンドを実行します。

```bash
cargo run --manifest-path rust/Cargo.toml -p neco-quotient-comparison-tests --example encoding_outcomes
```

## Rust の検査

```bash
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_encoding
```

検査は次の 3 点を確かめます。

- 保存した `rust-outcomes.json` が、現在のクレートの結果の正規のバイト列とバイト単位で一致すること
- 事例の名前が相異なり、結果に成功と、`message_too_long` を除く 8 種の条件が全て現れること ( `contributing` の中を含む )
- 正規のバイト列を作れた `canonical_bytes` の事例で、復号して符号化し直したバイト列が元と一致すること

出力を表示するには、`cargo test` の引数に `-- --nocapture` を加えます。

## 四言語の比較テスト

四言語のパッケージは、それぞれのテストの中に比較ランナーを持ちます。ランナーが 2 つの入力ファイルを読み、全件の結果を Rust の結果と比べる構成です。各言語のコマンドは、その言語のパッケージのディレクトリで実行します。

### Python

ディレクトリは `encoding/python` です。

```bash
python3 -m unittest discover -s tests -v
python3 -m mypy neco_quotient_encoding
```

### TypeScript

ディレクトリは `encoding/typescript` です。

```bash
npm test
npm run typecheck
```

### Java

ディレクトリは `encoding/java` で、ビルドの後にテストの `main` を実行します。

```sh
javac -Xlint:all -d build/classes $(find src -name '*.java')
java -ea -cp build/classes neco.quotient.encoding.EncodingTest
```

### Gleam

ディレクトリは `encoding/gleam` です。入力ファイルは、テストが外部関数として Erlang の関数を呼んで読みます。

```sh
gleam test
gleam format --check src test
gleam build
```

外部関数の宣言:

```gleam
// test/encoding_comparison.gleam ( file:read_file )
@external(erlang, "file", "read_file")
fn read_file(path: String) -> Result(BitArray, Dynamic)
```
