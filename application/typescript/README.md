# neco-quotient-application ( TypeScript )

鍵による有限の表で商上の適用を行い、範囲外の入力には範囲外の値 ( `residual` ) を返す TypeScript のパッケージです。

適用の意味は [docs/application.md](../../docs/application.md) に記載されています。

## 導入

Node.js 24.11.0 以降で動作し、実行時は ECMAScript の標準機能のみを使います。

```bash
npm install neco-quotient-application
```

## 公開 API

| 名前 | 役割 |
|---|---|
| `keyedBlocksOf` | 鍵と値の組の列から表を作る。`built` か、最初に重複した鍵を持つ `duplicate` を返す |
| `KeyedBlocks` | 鍵が相異なる表。`entries()` で組の列を構築時の順序で返す。構築子は非公開 |
| `apply` | 鍵で表を引く。`Map` による索引を使う |
| `Applied` | 適用の結果の和。種類は `kind` フィールドで区別する |
| `Construction` | 構築の結果の和。種類は `kind` フィールドで区別する |

鍵の比較は `Map` の規則 ( SameValueZero ) に従います。

## 使用例

```typescript
import { apply, keyedBlocksOf } from "neco-quotient-application";

const built = keyedBlocksOf([["accepted", 1], ["rejected", 2]] as const);
if (built.kind === "built") {
  const applied = apply(built.blocks, "accepted");
  if (applied.kind === "value") console.log("値", applied.value);
}
```

## 最初に重複した鍵

組を先頭から順に見て、それより前に同じ鍵が現れている最初の組の鍵を返します。`a, b, b, a` の列では `b` を返します。Lean の `keyedBlocksOf` と同じ規則です。

## 検査

`application/typescript` のディレクトリで、次のコマンドを実行します。

```bash
npm ci
npm run typecheck
npm test
npm run build
```

## ライセンス

MIT
