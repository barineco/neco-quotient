# 保持の判定の共通の比較

このディレクトリでは、保持の判定の結果を比べるための共通の事例を扱います。同じ事例を五つの実装言語の判定に渡し、判定の種類、保持理由の列、拒否の理由、証人のフィールドが Lean の結果と一致することを確かめます。

## ファイル

| ファイル | 内容 |
|---|---|
| `generate.py` | 判定の条件の組み合わせを規則から列挙し、`cases.json` を書く生成スクリプト |
| `cases.json` | 生成した入力。二千十六件の事例 |
| `lean-outcomes.json` | 各事例に Lean の `judgeErasure` を適用した結果。期待値はこのファイルだけ |
| `cost/` | 所属を判定する関数を受け取る関数の 1 回の判定費用を検査する、言語ごとの計数スクリプト |

## 入力の生成規則

識別子、基底、観測、復元の鍵、証人は文字列で具体化します。対象の識別子は全ての事例で同じ値です。

次の条件の全ての組み合わせを列挙します。

| 条件 | 値 |
|---|---|
| 対象の基底 | 指定なし、有効な基底に当たる、有効な基底に当たらない |
| 分岐の根 | 対象を含まない、含む |
| 将来の利用 | 対象を含まない、含む |
| 未完了の作用 | 対象を含まない、含む |
| 未完了の信号 | 対象を含まない、含む |
| 復元の手段 | 未指定と、下に挙げる 5 種 |
| 除く観測 | 空、1 件、2 件 |
| 保つ観測との重なり | 重なりなし、除く観測のうち 1 件が重なる、除く観測の全てが重なる |

復元の手段の 5 種:

- Source
- Checkpoint
- Replay
- ExternalReobservation
- Irrecoverable

`LiveSet` の各列には、対象と無関係な要素を 1 件入れます。除く観測が空の事例で実現できる重なりは、重なりなしの 1 通りです。除く観測の件数と重なりの組は 7 通りで、全体の数は 3 × 2 × 2 × 2 × 2 × 6 × 7 = 2016 件です。

除く観測の全てが重なる事例では、保つ観測の並びが除く観測の逆順です。保持理由の列が除く観測の順序に従うことを、この並びで確かめます。

## 入力と結果の形

フィールド名は小文字の単語を下線でつないで書きます。入力の復元の手段は `kind` で種類を示し、`null` が未指定を表します。

結果の `decision` は、`kind` が次のいずれかの値を取ります。

| `kind` | 持つフィールド |
|---|---|
| `dematerialize` | `witness` に、対象、復元の手段、除く観測を持つ |
| `retain` | `reasons` に、保持理由の列を判定の条件の順に持つ。各理由は種類と、値を持つ場合は値を持つ |
| `rejected` | `missing` に、不足した入力の種類を持つ |

不足した入力の種類は、復元の手段が未確定である場合と、除く観測が未宣言である場合の二つです。

## 再生成

入力を作り直すには、リポジトリのルートで次のコマンドを実行します。

```bash
python3 comparison/retention-judgment/generate.py
```

Lean の結果を作り直すには、`lean` ディレクトリで次のコマンドを実行します。

```bash
lake build
lake exe retention_compare ../comparison/retention-judgment/cases.json ../comparison/retention-judgment/lean-outcomes.json
```

## 各言語の検査

各言語の検査は、全件の判定を Lean の結果と比べます。

```bash
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_retention
cd retention/python && python3 -m unittest discover -s tests -v
cd retention/typescript && npm test
cd retention/java && javac -d build/classes $(find src -name '*.java') && java -ea -cp build/classes neco.quotient.retention.RetentionTest
cd retention/gleam && gleam test
```

各検査は、比較した件数と差の件数を出力へ書き、差が 1 件でもあれば失敗します。Rust の検査で出力を表示するには、`cargo test` の引数に `-- --nocapture` を加えます。出力の例:

```text
retention-judgment compared=2016 diff=0
retention-judgment-by compared=2016 diff=0
```

## 費用の検査

所属を判定する関数を各言語の集合の参照にした `judge_erasure_by` について、5 つの集合のそれぞれの件数 $n = 1000$ と $10n$ で、対象が全ての集合に無い場合 ( 5 つの関数が全て呼ばれて偽を返す ) の判定 1 回あたりの量 $s$ を数え、$s(10n)$ が $s(n)$ の 2 倍以下であることを確かめます。2 倍を超えると終了コード 1 で失敗します。量の数え方は [quotient-application/cost](../quotient-application) と同じです。リポジトリのルートで実行します。

```bash
python3 comparison/retention-judgment/cost/rust_cost.py
python3 comparison/retention-judgment/cost/python_cost.py
python3 comparison/retention-judgment/cost/ts_cost.py
python3 comparison/retention-judgment/cost/java_cost.py
python3 comparison/retention-judgment/cost/gleam_cost.py
```

- Rust: wasmtime の fuel。集合は `HashSet`
- Python: 命令の事象の回数。集合は `set`
- TypeScript: 実行したブロックの回数。集合は `Set`。所属を判定する関数の本体も数える
- Java: 計装したクラスが実行するバイトコードの命令数。集合は `HashSet`。所属を判定する関数を持つ検査のクラスも計装する
- Gleam: BEAM の reductions。集合は `gleam/set`。計測の前に 1 回の判定と GC を済ませる

標準ライブラリの内部のハッシュ索引は計測の対象外です。
