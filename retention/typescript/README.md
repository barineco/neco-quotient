# neco-quotient-retention ( TypeScript )

対象のデータを実体として保持すべきか、復元に委ねてよいかを判定する TypeScript の実装です。

判定の入力と結果は [docs/retention.md](../../docs/retention.md) に記載されています。

## 導入

Node.js 24.11.0 以降で動作し、実行時には ECMAScript の標準の機能のみを使います。リポジトリを取得してビルドします。

```bash
git clone https://github.com/barineco/neco-quotient.git
cd neco-quotient/retention/typescript
npm install
npm run build
```

## 公開 API

| 名前 | 役割 |
|---|---|
| `judgeErasure` | 宣言した利用、復元手段、観測から保持判定を返す |
| `judgeErasureBy` | 所属を判定する関数を受け取る関数 |
| `LiveMembership` | 有効な基底、分岐の根、将来の利用、未完了の作用と信号への所属を答える 5 つの関数を持つ型 |
| `ErasureRequest` | 判定対象、復元から除く観測、実体化解除の後も結果の取得を保つ観測を結び付ける |
| `LiveSet` | 対象に関係する利用と未完了の作用を表す |
| `Recoverability` | 復元手段の和。`kind` で区別する |
| `ErasureDecision` | 判定結果の和。`kind` で区別する |
| `DematerializeWitness` | 実体化解除の対象、復元手段、復元から除く観測を保持する |
| `RetentionReason` | 保持理由の和。`kind` で区別する |
| `MissingInput` | 不足した入力の種類を表す文字列の和 |
| `Equalities` | 識別子、基底、観測の等しさを判定する関数の組 |

判定結果の種類を表す `ErasureDecision` の `kind` は、以下の三種類のいずれかを取ります。

- `dematerialize`
- `retain`
- `rejected`

## 使用例

```ts
import { judgeErasure, type Equalities } from "neco-quotient-retention";

const equalities: Equalities<string, string, string> = {
  sameIdentifier: (left, right) => left === right,
  sameBasis: (left, right) => left === right,
  sameObservation: (left, right) => left === right,
};

const decision = judgeErasure(
  {
    target: "node-1",
    targetBasis: "basis-b",
    removedObservations: [],
    preservedObservations: ["obs-x"],
  },
  {
    activeBases: ["basis-a"],
    branchRoots: [],
    futureUses: ["node-2"],
    outstandingEffects: [],
    outstandingSignals: [],
  },
  { kind: "source", key: "source-ref" },
  equalities,
);

if (decision.kind === "dematerialize") {
  console.log("実体化解除", decision.witness.target);
}
```

上記のコード例の入力に対しては `dematerialize` が返されます。なお、復元手段を未確定として渡す場合は、第 3 引数に `null` を指定します。

## 所属を判定する関数での判定

状態を `Set` などの集合や索引で持つ場合は、`judgeErasureBy` に所属を判定する関数を渡します。

列を受け取る `judgeErasure` は、`LiveSet` の 5 つの配列を走査するため、1 回の判定の費用が配列の件数に比例します。一方で `judgeErasureBy` は、所属を判定する関数を必要な回数だけ呼びます。基底の関数が呼ばれるのは、対象の基底が指定されている場合だけです。

第 4 引数は、観測の等しさ `sameObservation` だけを持てばよく、識別子と基底の等しさは所属を判定する関数が決めます。

```ts
import { judgeErasureBy, type LiveMembership } from "neco-quotient-retention";

const futureUses = new Set(["node-2"]);
const membership: LiveMembership<string, string> = {
  activeBasis: () => false,
  branchRoot: () => false,
  futureUse: (target) => futureUses.has(target),
  outstandingEffect: () => false,
  outstandingSignal: () => false,
};
const decision = judgeErasureBy(
  { target: "node-1", targetBasis: null, removedObservations: [], preservedObservations: ["obs-x"] },
  membership,
  { kind: "source", key: "source-ref" },
  { sameObservation: (left, right) => left === right },
);
```

判定の本体は共通の関数 `judgeErasureBy` です。関数 `judgeErasure` は、入力の配列群から所属を判定する関数を作ってこの本体を呼び出します。

## TypeScript での表し方

結果は `kind` で区別する和で表されます。保持理由の列は、判定の条件の順です。判定の関数には、識別子、基底、観測の等しさを判定する関数の組を渡します。文字列であれば `===` で比べる関数で足ります。

## 検査

```bash
npm test
npm run typecheck
```

共通の比較は [comparison/retention-judgment](../../comparison/retention-judgment) の入力と Lean の結果を使います。

## ライセンス

MIT
