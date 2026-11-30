# 商上の適用

商上の適用は、入力を類に分類し、あらかじめ定めた有限の表からその類に対応する値を返す操作です。表の範囲外の入力には、残余 ( `residual` ) を返します。

この表は、類の鍵による有限の対応として定義します。入力から類の鍵を返す関数 ( 観測関数 ) は呼び出し元が用意し、鍵から値への表と適用の意味は neco-quotient が定めます。表と観測関数は独立に変わる値で、適用の結果は両者から計算されます。

## 型と関数

| 名前 | 役割 |
|---|---|
| 表の型 | 鍵と値の組の列。鍵は相異なる |
| 結果の型 | 適用の結果。値か `residual` のどちらか |
| 適用の関数 | 表を鍵で引く |
| 読み取りの関数 | 組の列を構築の時の順序で返す |
| 構築の関数 | 組の列から表を作る。鍵が重複する場合は失敗を返す |

結果の型の構成要素:

| 構成要素 | 持つ値 | 成立条件 |
|---|---|---|
| 値 | 表の中の値 | 鍵が表に含まれる |
| `residual` | 引いた鍵 | 鍵が表の範囲外にある |

表のフィールドは非公開です。構築の関数で鍵が相異なることを検査するため、検査を通過した表だけを適用の関数に渡すことができます。

## 構築の失敗

構築の関数では、組を先頭から順に調べ、それより前に同じ鍵が現れた最初の組の鍵を、型付きの失敗に入れて返します。例えば鍵の列が `a, b, b, a` の場合は `b` を返します。これは Lean の `keyedBlocksOf` が使う `firstDuplicate` と同じ規則であり、各言語の実装もこの規則に従います。

## Lean の定理

Lean の `NecoQuotient/Application.lean` には、次の型と関数が定義されています。

- `KeyedBlocks`: 表の型
- `Applied`: 結果の型
- `KeyedBlocks.apply`: 適用の関数
- `KeyedBlocks.blocks`: 表からブロック ( 類の領域と値の組、`Block` ) の列への変換
- `keyedBlocksOf`: 構築の関数

同ファイルで証明されている 6 件の定理:

| 定理 | 内容 |
|---|---|
| `apply_value_iff` | 適用の結果が値 $w$ であることは、変換したブロックの列に、領域が入力を含み値が $w$ のブロックがあることと同値 |
| `apply_residual_iff` | 適用の結果が `residual` であることは、変換したブロックの列のどの領域も入力を含まないことと同値 |
| `apply_congr` | 鍵が等しい入力の適用の結果は等しい |
| `apply_congr_obsEquiv` | 鍵を返す関数だけから成る観測関数族のもとで観測同値な入力は、適用の結果も等しいこと ( 合同 ) |
| `blocks_region_classBlock` | 変換したブロックの領域は、その領域の任意の点が属する類の領域と一致する |
| `keyedBlocksOf_ok_iff` | 構築の成功は鍵が相異なることと同値で、成功した時の組の列は入力と等しい |

各定理が依存する公理は、`Axioms` モジュールで検査しています。

## 言語ごとの実装

各言語のパッケージは、`certificate` と `retention` のパッケージから独立しています。

- Rust: [neco-quotient-application](../rust/neco-quotient-application)。構築は `keyed_blocks_of`、適用は `apply`
- Python: [neco-quotient-application](../application/python)。構築は `keyed_blocks_of`、適用は `apply`
- TypeScript: [neco-quotient-application](../application/typescript)。構築は `keyedBlocksOf`、適用は `apply`
- Java: [neco.quotient.application](../application/java)。構築は `Application.keyedBlocksOf`、適用は `Application.apply`
- Gleam: [neco_quotient_application](../application/gleam)。構築は `keyed_blocks_of`、適用は `apply`

適用時は、鍵のハッシュによる索引で表を引き、Gleam 実装では標準ライブラリの `dict` を索引に使います。また、Rust 実装では、適用時に追加のメモリ確保なしで動作します。

## 比較と費用の検査

[comparison/quotient-application](../comparison/quotient-application) の入力を各言語の実装と Lean の実行ファイルに与え、構築の成否および失敗時の鍵と、適用の結果 ( 種類、値、`residual` の鍵 ) について、各言語の出力を Lean の出力と全件で比べます。

費用の検査では、表の件数が 1000 件の場合と 10000 件の場合について、表に含まれる鍵を引く適用 1 回あたりの処理量を数え、10000 件のときの値が 1000 件のときの 2 倍以下であることを確かめます。数える処理量は言語ごとに異なります。

- Rust: wasmtime の fuel
- Python: バイトコードの命令数
- TypeScript: V8 の実行ブロックの回数
- Java: 計装したクラスのバイトコードの命令数
- Gleam: BEAM の reductions
