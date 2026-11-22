# neco-quotient-retention

対象のデータを実体として保持すべきか、復元に委ねてよいかを判定する crate です。

## 公開 API

| 名前 | 役割 |
|---|---|
| `judge_erasure` | 宣言した利用、復元手段、観測から保持判定を返す |
| `judge_erasure_by` | 所属を判定する関数を受け取る関数。`LiveMembership` を実装した値を渡す |
| `LiveMembership` | 有効な基底、分岐の根、将来の利用、未完了の作用と信号への所属を答える 5 つの関数を持つトレイト |
| `LiveFns` | 5 つのクロージャから `LiveMembership` を作る構造体 |
| `ErasureRequest` | 判定対象、復元から除く観測、実体化解除の後も結果の取得を保つ観測を結び付ける |
| `LiveSet` | 対象に関係する利用と未完了の作用を表す |
| `Recoverability` | データの復元手段とその証拠を表す |
| `ErasureDecision` | 実体化解除、保持、入力不足のいずれかを返す |
| `DematerializeWitness` | 実体化解除の対象、復元手段、復元から除く観測を保持する |
| `RetentionReason` | 対象の実体を保持する条件を表す |
| `MissingInput` | 不足した入力の種類を表す |

観測間の関係と各結果の成立条件は [docs/retention.md](../../docs/retention.md) を参照してください。

## 使用例

```rust
use neco_quotient_retention::{
    judge_erasure, ErasureDecision, ErasureRequest, LiveSet, MissingInput, Recoverability,
};

fn main() {
    let live = LiveSet {
        active_bases: vec!["basis-a"],
        branch_roots: vec![],
        future_uses: vec!["node-2"],
        outstanding_effects: vec![],
        outstanding_signals: vec![],
    };
    let request = ErasureRequest {
        target: "node-1",
        target_basis: Some("basis-b"),
        removed_observations: vec![],
        preserved_observations: vec!["obs-x"],
    };
    let recoverability: Option<Recoverability<&str, &str>> =
        Some(Recoverability::Source("source-ref"));

    match judge_erasure(request, &live, recoverability) {
        ErasureDecision::Dematerialize(witness) => {
            println!("実体化解除: {}", witness.target);
        }
        ErasureDecision::Retain(reasons) => {
            println!("保持: {} 件の理由", reasons.len());
        }
        ErasureDecision::Rejected(MissingInput::RecoverabilityUnknown) => {
            println!("復元手段が未確定");
        }
        ErasureDecision::Rejected(MissingInput::RemovedObservationsUndeclared) => {
            println!("除外する観測が未宣言");
        }
    }
}
```

この例の入力と結果は以下の値を取ります。

- 復元手段: 元の入力から `obs-x` の結果を復元する
- 復元から除く観測: 空の列
- 実体化解除の後も結果の取得を保つ観測: `obs-x`
- 保持理由: 0 件

この入力に対しては `Dematerialize` が返されます。

## 所属を判定する関数での判定

状態を集合や索引で持つ場合は、`judge_erasure_by` に所属を判定する関数を渡します。集合には `HashSet` などを使うことができます。

列を受け取る `judge_erasure` は、`LiveSet` の 5 つの列を走査するため、1 回の判定の費用が列の件数に比例します。一方で `judge_erasure_by` は、列の構築を省いて所属を判定する関数を必要な回数だけ呼びます。基底の関数が呼ばれるのは、対象の基底が指定されている場合だけです。

```rust
use neco_quotient_retention::{judge_erasure_by, ErasureRequest, LiveFns, Recoverability};
use std::collections::HashSet;

let future_uses: HashSet<&str> = HashSet::from(["node-2"]);
let none: HashSet<&str> = HashSet::new();
let membership = LiveFns {
    active_basis: |basis: &&str| none.contains(basis),
    branch_root: |target: &&str| none.contains(target),
    future_use: |target: &&str| future_uses.contains(target),
    outstanding_effect: |target: &&str| none.contains(target),
    outstanding_signal: |target: &&str| none.contains(target),
};
let request = ErasureRequest {
    target: "node-1",
    target_basis: None,
    removed_observations: Vec::<&str>::new(),
    preserved_observations: vec!["obs-x"],
};
let decision = judge_erasure_by(
    request,
    &membership,
    Some(Recoverability::<&str, &str>::Source("source-ref")),
);
```

型 `LiveSet` も `LiveMembership` を実装しています。

判定の本体は共通の関数 `judge_erasure_by` です。`judge_erasure` はこの本体を呼び出します。

## Lean との対応と検査

Lean の `Retention` モジュールが判定の必要十分性を証明しています。Rust 実装との一致は、[comparison/retention-judgment](../../comparison/retention-judgment) の 2016 件の事例で Lean の結果と比較して確かめています。

```bash
cd rust && cargo test -p neco-quotient-retention
cd rust && cargo test -p neco-quotient-comparison-tests --test comparison_retention -- --nocapture
```

## ライセンス

MIT
