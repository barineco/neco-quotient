# neco_quotient_retention ( Gleam )

対象のデータを実体として保持すべきか、復元に委ねてよいかを判定する Gleam の実装です。

判定の入力と結果は [docs/retention.md](../../docs/retention.md) に記載されています。

## 導入

Erlang ターゲットで動作し、`gleam_stdlib` のみに依存します。リポジトリの `retention/gleam` ディレクトリを依存に指定します。

```toml
[dependencies]
neco_quotient_retention = { path = "../neco-quotient/retention/gleam" }
```

## 公開 API

モジュールは `neco_quotient_retention` です。

| 名前 | 役割 |
|---|---|
| `judge_erasure` | 宣言した利用、復元手段、観測から保持判定を返す |
| `judge_erasure_by` | 所属を判定する関数を受け取る関数 |
| `LiveMembership` | 有効な基底、分岐の根、将来の利用、未完了の作用と信号への所属を答える 5 つの関数を持つ型 |
| `live_membership_of_live_set` | 列から所属の関数を持つ値を作る |
| `ErasureRequest` | 判定対象、復元から除く観測、実体化解除の後も結果の取得を保つ観測を結び付ける |
| `LiveSet` | 対象に関係する利用と未完了の作用を表す |
| `Recoverability` | 復元手段の型 |
| `ErasureDecision` | 判定結果の型 |
| `DematerializeWitness` | 実体化解除の対象、復元手段、復元から除く観測を保持する |
| `RetentionReason` | 保持理由の型。外部の再観測は `ExternalReobservationReason` で表す |
| `MissingInput` | 不足した入力の種類を表す型 |

`ErasureDecision` の構成子:

- `Dematerialize`
- `Retain`
- `Rejected`

型の引数は総称の型で受けます。識別子、基底、観測は `==` で比べられる値です。

## 使用例

```gleam
import gleam/io
import gleam/option.{Some}
import neco_quotient_retention.{
  Dematerialize, ErasureRequest, LiveSet, Rejected, Retain, Source, judge_erasure,
}

pub fn main() {
  let live =
    LiveSet(
      active_bases: ["basis-a"],
      branch_roots: [],
      future_uses: ["node-2"],
      outstanding_effects: [],
      outstanding_signals: [],
    )
  let request =
    ErasureRequest(
      target: "node-1",
      target_basis: Some("basis-b"),
      removed_observations: [],
      preserved_observations: ["obs-x"],
    )
  case judge_erasure(request, live, Some(Source("source-ref"))) {
    Dematerialize(witness) -> io.println("実体化解除 " <> witness.target)
    Retain(_) -> io.println("保持")
    Rejected(_) -> io.println("入力不足")
  }
}
```

上記のコード例の入力に対しては `Dematerialize` が返されます。なお、復元手段を未確定として渡す場合は、第 3 引数に `None` を指定します。

## 所属を判定する関数での判定

状態を集合や索引で持つ場合は、`judge_erasure_by` に所属を判定する関数を渡します。集合には `gleam/set` や `gleam/dict` を使うことができます。

列を受け取る `judge_erasure` は、`LiveSet` の 5 つの列を走査するため、1 回の判定の費用が列の件数に比例します。一方で `judge_erasure_by` は、所属を判定する関数を必要な回数だけ呼びます。基底の関数が呼ばれるのは、対象の基底が `Some` の場合だけです。

```gleam
import gleam/set
import neco_quotient_retention.{LiveMembership, judge_erasure_by}

let future_uses = set.from_list(["node-2"])
let membership =
  LiveMembership(
    active_basis: fn(_) { False },
    branch_root: fn(_) { False },
    future_use: fn(target) { set.contains(future_uses, target) },
    outstanding_effect: fn(_) { False },
    outstanding_signal: fn(_) { False },
  )
let decision = judge_erasure_by(request, membership, Some(Source("source-ref")))
```

判定の本体は共通の関数 `judge_erasure_by` です。列を受け取る `judge_erasure` は、`live_membership_of_live_set` の結果を渡してこの本体を呼び出します。

## 検査

`retention/gleam` のディレクトリで、次のコマンドを実行します。

```sh
gleam test
gleam format --check src test
```

共通の比較は [comparison/retention-judgment](../../comparison/retention-judgment) の入力と Lean の結果を使います。

## ライセンス

MIT
