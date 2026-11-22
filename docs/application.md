# 商上の適用

商上の適用は、入力を類に分類し、類に対応する値を返す操作です。範囲の外の入力には範囲外の値 ( `residual` ) を返します。

適用は、類の鍵による有限の表として定義します。入力から類の鍵を返す関数 ( 観測関数 ) は呼び出し元が用意し、鍵から値への表と適用の意味は neco-quotient が定めます。表と観測関数は独立に変わる値で、適用の結果は両者から計算されます。

## 型と関数

| 名前 | 役割 |
|---|---|
| 表の型 | 鍵と値の組の列。鍵は相異なる |
| 結果の型 | 適用の結果。値か `residual` のどちらか |
| 適用を行う関数 | 表を鍵で引く |
| 読み取りの関数 | 組の列を構築の時の順序で返す |
| 構築を行う関数 | 組の列から表を作る。鍵が重複する場合は失敗を返す |

結果の型の構成要素:

| 構成要素 | 持つ値 | 成立条件 |
|---|---|---|
| 値 | 表の中の値 | 鍵が表に含まれる |
| `residual` | 引いた鍵 | 鍵が表の範囲外にある |

表のフィールドは非公開です。構築を行う関数が鍵の相異を検査し、検査済みの表だけが適用を行う関数に渡ります。

## 構築の失敗

構築を行う関数は、組を先頭から順に見ます。それより前に同じ鍵が現れている最初の組の鍵を、型付きの失敗に入れて返します。鍵の列が `a, b, b, a` の場合は `b` を返します。Lean の `keyedBlocksOf` が使う `firstDuplicate` と同じ規則で、各言語はこの規則を写します。

## Lean の定理

Lean の `NecoQuotient/Application.lean` は、次の型と関数を定義します。

- `KeyedBlocks`: 表の型
- `Applied`: 結果の型
- `KeyedBlocks.apply`: 適用
- `KeyedBlocks.blocks`: 表から `Block` の列への変換
- `keyedBlocksOf`: 構築を行う関数

証明する 6 件の定理:

| 定理 | 内容 |
|---|---|
| `apply_value_iff` | 適用の結果が値 $w$ であることは、変換したブロックの列に、領域が入力を含み値が $w$ のブロックがあることと同値 |
| `apply_residual_iff` | 適用の結果が `residual` であることは、変換したブロックの列のどの領域も入力を含まないことと同値 |
| `apply_congr` | 鍵が等しい入力の適用の結果は等しい |
| `apply_congr_obsEquiv` | 鍵の関数だけの観測関数族についての観測同値で述べた合同 |
| `blocks_region_classBlock` | 変換したブロックの領域は、その領域の任意の点が属する類の領域と一致する |
| `keyedBlocksOf_ok_iff` | 構築の成功は鍵が相異なることと同値で、成功した時の組の列は入力と等しい |

各定理が使う公理の確認は、`Axioms` モジュールの検査が担います。

## 言語ごとの実装

各言語のパッケージは、`certificate` と `retention` のパッケージから独立しています。

- Rust: クレート [neco-quotient-application](../rust/neco-quotient-application)。構築は `keyed_blocks_of`、適用は `apply`
- Python: パッケージ [neco-quotient-application](../application/python)。構築は `keyed_blocks_of`、適用は `apply`
- TypeScript: パッケージ [neco-quotient-application](../application/typescript)。構築は `keyedBlocksOf`、適用は `apply`
- Java: パッケージ [neco.quotient.application](../application/java)。構築は `Application.keyedBlocksOf`、適用は `Application.apply`
- Gleam: パッケージ [neco_quotient_application](../application/gleam)。構築は `keyed_blocks_of`、適用は `apply`

適用は鍵のハッシュによる索引で表を引きます。Gleam は標準ライブラリの `dict` を使います。Rust の適用は追加のメモリ確保なしで動作します。

## 比較と費用の検査

[comparison/quotient-application](../comparison/quotient-application) の入力で、構築の成否と失敗の鍵、適用の結果の種類、値、`residual` の鍵を、Lean の実行ファイルの出力と全件で比べます。

費用の検査は、表の件数 1000 と 10000 で、表にある鍵を引く適用 1 回あたりの量を数え、後者が前者の 2 倍以下であることを確かめます。数える量は言語ごとに異なります。

- Rust: wasmtime の fuel
- Python: バイトコードの命令数
- TypeScript: V8 の実行ブロックの回数
- Java: 計装したクラスのバイトコードの命令数
- Gleam: BEAM の reductions
