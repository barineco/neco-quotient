# 保持の判定

呼び出し元が `ErasureRequest.target` に関連付けた値を、以下「データ」と呼びます。データには、保存済みの成果物と、再計算できる一時的な値の両方が含まれます。データが保存先やメモリに配置され、その実体から直接取得できる状態が「実体化」です。

保持判定は、対象の利用状況と復元手段、関連する観測を受け取り、実体を保持する理由または実体化解除の証拠を返します。実際の削除や復元は、判定結果を受け取ったプログラムが行います。

## 観測の指定

`ErasureRequest` は、観測について次の二つの列を持ちます。

- `removed_observations`: 採用した復元手段が再現の対象から除く観測
- `preserved_observations`: 実体化解除の後も結果を取得できる状態に保つ観測

復元手段が `Irrecoverable` の場合、二つの列の共通部分に含まれる観測は、実体化解除によって結果の取得手段を失います。

$$
\mathrm{removed\_observations}\cap\mathrm{preserved\_observations}
$$

共通部分の各要素は `ObservationNotPreserved` という保持理由になり、対象の実体は保持されます。共通部分が空で、ほかの保持理由も空である場合、`Dematerialize` が成立します。

## 判定の入力

| 入力 | 表す関係 |
|---|---|
| `ErasureRequest` | 対象、対象の基底、復元の対象から除く観測、実体化解除の後も結果の取得を保つ観測 |
| `LiveSet` | 有効な基底、分岐の根、将来の利用、未完了の作用と信号 |
| `Option<Recoverability>` | 採用した復元手段、または復元手段が未確定であること |

呼び出し元は、対象に関係する利用と未完了の作用を網羅した `LiveSet` を渡します。復元手段の参照と証拠は対象のデータに対応し、復元結果は、その手段が再現の対象から除く観測 ( `removed_observations` ) 以外について、元の結果と一致する必要があります。

## 判定の結果

| 結果 | 成立条件と値 |
|---|---|
| `Dematerialize` | 保持理由が空であり、対象、復元手段、復元の対象から除く観測を返す |
| `Retain` | 一つ以上の保持理由が成立し、判定条件の順に理由を返す |
| `Rejected` | 復元手段または復元不能になる観測の宣言が不足し、不足した入力の種類を返す |

保持理由は、有効な基底や将来の利用、未完了の作用、結果の取得手段を失う観測など、判定条件の順に求められます。同じ対象が利用の列に複数回現れても、理由は利用の種類ごとに一つです。

## 所属を判定する関数での呼び出し

関数 `judgeErasure` は、`LiveSet` の 5 つの列への所属を列の走査で調べます。1 回の判定の費用は、列の件数に比例します。状態を集合や索引で持つ場合は、列を作らずに、所属を判定する関数を渡します。

| 関数 | 所属の与え方 | 1 回の判定の費用 |
|---|---|---|
| `judgeErasure` | `LiveSet` の 5 つの列 | 列の件数に比例する |
| `judgeErasureBy` | 5 つの所属判定関数を持つ `LiveMembership` | 所属を判定する関数を呼ぶ回数 ( 最大 5 回 ) と、その関数の費用による |

所属を判定する関数をまとめた `LiveMembership` は、次の 5 つの関数を持ちます。

- `activeBasis`: 基底が有効かを返す
- `branchRoot`: 対象が分岐の根かを返す
- `futureUse`: 対象に将来の利用があるかを返す
- `outstandingEffect`: 対象に未完了の作用があるかを返す
- `outstandingSignal`: 対象に未完了の信号があるかを返す

判定は所属を判定する関数のみで決まります。基底の関数は、対象の基底が指定されている場合にのみ呼び出します。保持理由の順序は、`judgeErasure` と同じです。

列から所属を判定する関数を作る関数 `LiveMembership.ofLiveSet` があります。Lean の 2 つの定理が、2 つの呼び出し関数の関係と、解除の条件を示します。

- `judgeErasureBy_ofLiveSet`: 列から作った所属判定関数での判定は、列を受ける関数の判定と等しい
- `judgeErasureBy_dematerialize_iff`: 解除を返すことは、復元の手段が与えられ、5 つの所属判定関数が全て偽で、外部の再観測でなく、復元できない場合は除く観測が宣言されて保つ観測と重ならないことと同値である

呼び出し元での使い分け:

- 状態を `LiveSet` の列で持つ場合は、`judgeErasure` を使う
- 状態を集合や索引で持つ場合は、集合や索引の参照を所属判定関数にして `judgeErasureBy` を使う

各言語の実装では、`judgeErasure` が列から所属を判定する関数を作って `judgeErasureBy` を呼びます。判定の本体は共通です。

## 実体化解除後の扱い

`Dematerialize` は、対象に関連付くデータの実体を破棄し、将来の取得を宣言済みの復元手段へ委ねられることを示します。元の対象や来歴、判定に用いた証拠は、以後の復元と照合のために判定結果の受け手が保持します。

## 言語ごとの実装

五つの実装言語は、同じ判定の条件と同じ順序の保持理由を持ちます。型と関数の名前は、フィールドの名前と順序を Lean に合わせ、各言語の命名の慣例だけを変えています。実装と使用例は、各パッケージの README に記載されています。

| 言語 | パッケージ | 判定の関数 |
|---|---|---|
| Rust | [`neco-quotient-retention`](../rust/neco-quotient-retention) | `judge_erasure` |
| Python | [`neco-quotient-retention`](../retention/python) | `judge_erasure` |
| TypeScript | [`neco-quotient-retention`](../retention/typescript) | `judgeErasure` |
| Java | [`neco.quotient.retention`](../retention/java) | `Retention.judgeErasure` |
| Gleam | [`neco_quotient_retention`](../retention/gleam) | `judge_erasure` |

所属を判定する関数を受け取る関数の言語別の対応:

| 言語 | 所属を判定する関数を受け取る関数 |
|---|---|
| Rust | `judge_erasure_by` |
| Python | `judge_erasure_by` |
| TypeScript | `judgeErasureBy` |
| Java | `Retention.judgeErasureBy` |
| Gleam | `judge_erasure_by` |

各言語の判定は、[comparison/retention-judgment](../comparison/retention-judgment) の二千十六件の事例で、Lean の `judgeErasure` の結果と一致することを確かめています。所属を判定する関数を受け取る関数も、同じ事例を列への所属判定関数にして渡し、Lean の結果と一致することを確かめています。

言語ごとの違いは、等値比較の渡し方と関数渡しの表現の二点です。

- 引数の扱いにおける言語間の差: TypeScript の `judgeErasure` は識別子・基底・観測の比較関数をまとめた `Equalities` を第 4 引数に取る。一方で TypeScript の `judgeErasureBy` は観測を比較する `sameObservation` だけを取る。他言語では両関数とも各言語標準の等値比較を用いる
- Rust では `LiveMembership` トレイトを実装した値として渡し、5 つのクロージャからは `LiveFns` で構築する
