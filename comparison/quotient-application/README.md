# 商上の適用の共通の比較

このディレクトリでは、商上の適用の結果を比べるための共通の事例を扱います。同じ事例を五つの実装言語に渡し、構築の成否と失敗の鍵、適用の結果の種類、値、範囲外の値 ( `residual` ) の鍵が Lean の結果と一致することを確かめます。

## ファイル

| ファイル | 内容 |
|---|---|
| `generate.py` | 表の鍵の数、重複、引く鍵の組み合わせを規則から列挙し、`cases.json` を書く生成スクリプト |
| `cases.json` | 生成した入力。63 件の事例 |
| `lean-outcomes.json` | 各事例に Lean の構築の関数と適用の関数を適用した結果。期待値はこのファイルだけ |
| `cost/` | 適用 1 回あたりの費用の検査。言語ごとの計数スクリプト |

## 入力の生成規則

鍵は k0、k1、k2 のように、値は v0、v1、v2 のように、文字列で具体化します。表の組は添字の順に並びます。

次の条件の組み合わせを列挙します。

| 条件 | 値 |
|---|---|
| 表の鍵の数 | 0、1、2、8、64 |
| 重複 | 無し、先頭の鍵が末尾に再び現れる、中ほどの鍵が末尾に再び現れる、同じ鍵が 3 回現れる、2 種類の鍵が重複する |
| 引く鍵 | 表の先頭の鍵、中ほどの鍵、末尾の鍵、表に無い鍵 ( `absent` ) 、空の文字列 |

中ほどの鍵は添字が鍵の数の半分の組の鍵です。末尾の鍵は最後の組の鍵です。引く鍵は、重複のある表では重複を置いた後の表の鍵です。

重複の種類:

- 先頭の鍵が再び現れる: 最後の組の鍵を先頭の鍵にする
- 中ほどの鍵が再び現れる: 最後の組の鍵を中ほどの鍵にする
- 同じ鍵が 3 回現れる: 中ほどの組と最後の組の鍵を先頭の鍵にする
- 2 種類の鍵が重複する: 最後から 2 番目の組の鍵を中ほどの鍵に、最後の組の鍵を先頭の鍵にする。最初に重複した鍵 ( 中ほどの鍵 ) と、最初に現れた鍵が後で重複した鍵 ( 先頭の鍵 ) が異なる事例で、「最初に重複した鍵」の規則を確かめる

### 実現できない組

次の組は実現できないため除きます。

- 鍵の数が 0: 先頭、中ほど、末尾の鍵を引く事例と、全ての重複の事例
- 鍵の数が 1: 末尾の鍵 ( 先頭の鍵と同じ組 ) と中ほどの鍵を引く事例と、全ての重複の事例
- 鍵の数が 2: 中ほどの鍵 ( 3 組以上が必要 ) を引く事例と、中ほどの鍵の再出現、3 回の出現、2 種類の重複の事例
- 重複のある事例で鍵の数が 8 と 64 の組は全て実現できます

全体の数は、重複が無い 5 × 5 のうち実現できる 19 件と、重複のある事例 44 件を合わせた 63 件です。重複のある事例の構築は、引く鍵によらず失敗します。

## 入力と結果の形

入力のフィールド:

- `entries`: 鍵と値の組の列。各組は `key` フィールドと `value` フィールドを持つ
- `lookup`: 引く鍵

結果の `construction` は、`kind` が次のいずれかの値を取ります。

| `kind` | 持つフィールド |
|---|---|
| `ok` | `entries` に、構築時の順序の組の列を持つ。`application` に適用の結果を持つ |
| `duplicate` | `key` に、最初に重複した鍵を持つ。`application` は `null` |

適用の結果の種類は、次のどちらかです。

- 値: 値のフィールドに表の中の値を持つ
- `residual`: 鍵のフィールドに引いた鍵を持つ

## 再生成

入力を作り直すには、リポジトリのルートで次のコマンドを実行します。

```bash
python3 comparison/quotient-application/generate.py
```

Lean の結果を作り直すには、`lean` ディレクトリで次のコマンドを実行します。

```bash
lake build
lake exe application_compare ../comparison/quotient-application/cases.json ../comparison/quotient-application/lean-outcomes.json
```

## 各言語の検査

各言語の検査は、全件の結果を Lean の結果と比べます。

```bash
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_application -- --nocapture
cd application/python && python3 -m unittest discover -s tests -v
cd application/typescript && npm test
cd application/java && javac -d build/classes $(find src/main -name '*.java') && javac -cp build/classes -d build/test-classes $(find src/test -name '*.java') && java -ea -cp build/classes:build/test-classes neco.quotient.application.ApplicationTest
cd application/gleam && gleam test
```

各検査は、比較した件数と差の件数を出力へ書き、差が 1 件でもあれば失敗します。出力の例:

```text
quotient-application compared=63 diff=0
```

## 費用の検査

表の件数 $n = 1000$ と $10n$ で、表にある鍵を引く適用 1 回あたりの量 $s$ を数え、$s(10n)$ が $s(n)$ の 2 倍以下であることを確かめます。2 倍を超えると終了コード 1 で失敗します。リポジトリのルートで実行します。

```bash
python3 comparison/quotient-application/cost/rust_cost.py
python3 comparison/quotient-application/cost/python_cost.py
python3 comparison/quotient-application/cost/ts_cost.py
python3 comparison/quotient-application/cost/java_cost.py
python3 comparison/quotient-application/cost/gleam_cost.py
```

- Rust: wasmtime の fuel。WebAssembly のゲストを実行し、準備の分を引いた適用 1 回あたりの差
- Python: 命令の事象の回数。`sys.monitoring` が通知する
- TypeScript: 実行したブロックの回数。最適化を止めた `node` で、V8 の精密なカバレッジから数える
- Java: 計装したクラスが実行するバイトコードの命令数。JDK 内蔵の ASM による計装エージェントが数える
- Gleam: BEAM の reductions

各量は、同じ入力で 2 回 ( Gleam は 3 回 ) 数え、値が一致することも確かめます。Python、TypeScript、Java の量は、その言語で書かれたパッケージの命令だけを対象とし、標準ライブラリの内部のハッシュ索引は計測の対象外です。
