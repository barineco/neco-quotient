# neco.quotient.retention

対象のデータを実体として保持すべきか、復元に委ねてよいかを判定する Java の実装です。

判定の入力と結果は [docs/retention.md](../../docs/retention.md) に記載されています。

## 導入

JDK 21 以降で動作し、JDK の標準ライブラリのみに依存します。リポジトリを取得し、ソースから JAR を作ります。

```sh
git clone https://github.com/barineco/neco-quotient.git
cd neco-quotient/retention/java
javac -d build/classes $(find src/main -name '*.java')
jar --create --file build/neco-quotient-retention.jar -C build/classes .
```

利用時は、作った JAR をクラスパスに加えます。

## 公開 API

パッケージは `neco.quotient.retention` です。

| 名前 | 役割 |
|---|---|
| `Retention.judgeErasure` | 宣言した利用、復元手段、観測から保持判定を返す |
| `Retention.judgeErasureBy` | 所属を判定する関数を受け取る関数 |
| `LiveMembership` | 有効な基底、分岐の根、将来の利用、未完了の作用と信号への所属を答える 5 つの `Predicate` を持つレコード |
| `ErasureRequest` | 判定対象、復元から除く観測、実体化解除の後も結果の取得を保つ観測を結び付ける |
| `LiveSet` | 対象に関係する利用と未完了の作用を表す |
| `Recoverability` | 復元手段の `sealed` インターフェース |
| `ErasureDecision` | 判定結果の `sealed` インターフェース |
| `DematerializeWitness` | 実体化解除の対象、復元手段、復元から除く観測を保持する |
| `RetentionReason` | 保持理由の `sealed` インターフェース |
| `MissingInput` | 不足した入力の種類を表す列挙 |

`ErasureDecision` の構成要素:

- `ErasureDecision.Dematerialize`
- `ErasureDecision.Retain`
- `ErasureDecision.Rejected`

型の引数は総称の型で受けます。識別子、基底、観測は `equals` で比べられる値です。

## 使用例

```java
import java.util.List;
import java.util.Optional;

import neco.quotient.retention.ErasureDecision;
import neco.quotient.retention.ErasureRequest;
import neco.quotient.retention.LiveSet;
import neco.quotient.retention.Recoverability;
import neco.quotient.retention.Retention;

public final class Example {
    public static void main(String[] args) {
        LiveSet<String, String> live = new LiveSet<>(
                List.of("basis-a"), List.of(), List.of("node-2"), List.of(), List.of());
        ErasureRequest<String, String, String> request = new ErasureRequest<>(
                "node-1", Optional.of("basis-b"), List.of(), List.of("obs-x"));
        Optional<Recoverability<String, String>> recoverability =
                Optional.of(new Recoverability.Source<>("source-ref"));

        ErasureDecision<String, String, String, String, String> decision =
                Retention.judgeErasure(request, live, recoverability);
        if (decision instanceof ErasureDecision.Dematerialize<String, String, String, String, String> d) {
            System.out.println("実体化解除 " + d.witness().target());
        }
    }
}
```

上記のコード例の入力に対しては `Dematerialize` が返されます。なお、復元手段を未確定として渡す場合は、第 3 引数に `Optional.empty()` を指定します。

## 所属を判定する関数での判定

状態を集合や索引で持つ場合は、`Retention.judgeErasureBy` に所属を判定する関数を渡します。集合には `HashSet` などを使うことができます。

列を受け取る `judgeErasure` は、`LiveSet` の 5 つの列を走査するため、1 回の判定の費用が列の件数に比例します。一方で `judgeErasureBy` は、所属を判定する関数を必要な回数だけ呼びます。基底の関数が呼ばれるのは、対象の基底が指定されている場合だけです。

```java
Set<String> futureUses = Set.of("node-2");
LiveMembership<String, String> membership = new LiveMembership<>(
        basis -> false,
        target -> false,
        futureUses::contains,
        target -> false,
        target -> false);
ErasureDecision<String, String, String, String, String> decision =
        Retention.judgeErasureBy(request, membership, recoverability);
```

関数 `LiveMembership.ofLiveSet(live)` は、`LiveSet` の列から所属を判定する関数を作ります。

判定の本体は共通の関数 `judgeErasureBy` であり、`judgeErasure` は所属を判定する関数を持つ値を作ってこの本体を呼び出します。

## Java での表し方

結果は `sealed` インターフェースで表され、型パターンで区別します。保持理由の列は、判定の条件の順です。

## 検査

```sh
cd retention/java
javac -Xlint:all -d build/classes $(find src -name '*.java')
java -ea -cp build/classes neco.quotient.retention.RetentionTest
```

共通の比較は [comparison/retention-judgment](../../comparison/retention-judgment) の入力と Lean の結果を使います。ビルドの生成物は、Git の管理対象から除外されています。

## ライセンス

MIT
