# neco-quotient-retention ( Python )

対象のデータを実体として保持すべきか、復元に委ねてよいかを判定する Python のパッケージです。

判定の入力と結果は [docs/retention.md](../../docs/retention.md) に記載されています。

## 導入

Python 3.14 以降で動作し、標準ライブラリのみに依存します。リポジトリの `retention/python` ディレクトリから導入します。

```bash
pip install "git+https://github.com/barineco/neco-quotient.git#subdirectory=retention/python"
```

## 公開 API

| 名前 | 役割 |
|---|---|
| `judge_erasure` | 宣言した利用、復元手段、観測から保持判定を返す |
| `judge_erasure_by` | 所属を判定する関数を受け取る関数 |
| `LiveMembership` | 有効な基底、分岐の根、将来の利用、未完了の作用と信号への所属を答える 5 つの関数を持つ |
| `ErasureRequest` | 判定対象、復元から除く観測、実体化解除の後も結果の取得を保つ観測を結び付ける |
| `LiveSet` | 対象に関係する利用と未完了の作用を表す |
| `Recoverability` | 復元手段の和 |
| `ErasureDecision` | 判定結果の和 |
| `DematerializeWitness` | 実体化解除の対象、復元手段、復元から除く観測を保持する |
| `RetentionReason` | 保持理由の和 |
| `MissingInput` | 不足した入力の種類を表す列挙 |

和の構成要素:

| 和 | 構成要素 |
|---|---|
| `Recoverability` | `Source` |
| `Recoverability` | `Checkpoint` |
| `Recoverability` | `Replay` |
| `Recoverability` | `ExternalReobservation` |
| `Recoverability` | `Irrecoverable` |
| `ErasureDecision` | `Dematerialize` |
| `ErasureDecision` | `Retain` |
| `ErasureDecision` | `Rejected` |
| `RetentionReason` | `ActiveBasis` |
| `RetentionReason` | `BranchRoot` |
| `RetentionReason` | `FutureUse` |
| `RetentionReason` | `OutstandingEffect` |
| `RetentionReason` | `OutstandingSignal` |
| `RetentionReason` | `ExternalReobservationReason` |
| `RetentionReason` | `ObservationNotPreserved` |

型の引数は総称の型で受けます。識別子、基底、観測は `==` で比べられる値です。

## 使用例

```python
from neco_quotient_retention import (
    Dematerialize,
    ErasureRequest,
    LiveSet,
    Rejected,
    Retain,
    Source,
    judge_erasure,
)

live = LiveSet(
    active_bases=["basis-a"],
    branch_roots=[],
    future_uses=["node-2"],
    outstanding_effects=[],
    outstanding_signals=[],
)
request = ErasureRequest(
    target="node-1",
    target_basis="basis-b",
    removed_observations=[],
    preserved_observations=["obs-x"],
)

decision = judge_erasure(request, live, Source("source-ref"))
if isinstance(decision, Dematerialize):
    print("実体化解除", decision.witness.target)
elif isinstance(decision, Retain):
    print("保持", len(decision.reasons))
elif isinstance(decision, Rejected):
    print("入力不足", decision.missing)
```

上記のコード例の入力に対しては `Dematerialize` が返されます。なお、復元手段を未確定として渡す場合は、第 3 引数に `None` を指定します。

## Python での表し方

結果は和で表され、`isinstance` で区別します。保持理由の列は、判定の条件の順です。判定は入力だけから結果を返す関数です。

## 検査

`retention/python` のディレクトリで、次のコマンドを実行します。

```bash
python3 -m unittest discover -s tests -v
python3 -m mypy neco_quotient_retention
```

共通の比較は [comparison/retention-judgment](../../comparison/retention-judgment) の入力と Lean の結果を使います。

## 所属を判定する関数での判定

状態を `set` などの集合や索引で持つ場合は、`judge_erasure_by` に所属を判定する関数を渡します。

列を受け取る `judge_erasure` は、`LiveSet` の 5 つの列を走査するため、1 回の判定の費用が列の件数に比例します。一方で `judge_erasure_by` は、所属を判定する関数を必要な回数だけ呼びます。基底の関数が呼ばれるのは、対象の基底が指定されている場合だけです。

```python
from neco_quotient_retention import ErasureRequest, LiveMembership, Source, judge_erasure_by

future_uses = {"node-2"}
membership = LiveMembership(
    active_basis=lambda basis: False,
    branch_root=lambda target: False,
    future_use=lambda target: target in future_uses,
    outstanding_effect=lambda target: False,
    outstanding_signal=lambda target: False,
)
request = ErasureRequest("node-1", None, [], ["obs-x"])
decision = judge_erasure_by(request, membership, Source("source-ref"))
```

関数 `LiveMembership.of_live_set(live)` は、`LiveSet` の列から所属を判定する関数を作ります。判定の本体は共通の関数 `judge_erasure_by` です。関数 `judge_erasure` は `LiveMembership.of_live_set` の結果を渡してこの本体を呼び出します。

## ライセンス

MIT
