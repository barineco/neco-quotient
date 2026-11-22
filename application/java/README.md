# neco-quotient-application ( Java )

鍵による有限の表で商上の適用を行い、範囲外の入力には範囲外の値 ( `residual` ) を返す Java のパッケージです。

適用の意味は [docs/application.md](../../docs/application.md) に記載されています。Java 21 以降で動作し、依存は標準ライブラリだけです。パッケージ名は `neco.quotient.application` です。

## 導入

JDK 21 以降で動作し、JDK の標準ライブラリのみに依存します。リポジトリを取得し、ソースから JAR を作ります。

```sh
git clone https://github.com/barineco/neco-quotient.git
cd neco-quotient/application/java
javac -Xlint:all -Werror -d build/classes $(find src/main -name '*.java')
jar --create --file build/neco-quotient-application.jar -C build/classes .
```

利用時は、作った JAR をクラスパスに加えます。

## 公開 API

| 名前 | 役割 |
|---|---|
| `Application.keyedBlocksOf` | `Entry` の列から表を作る。`Construction.Built` か、最初に重複した鍵を持つ `Construction.Duplicate` を返す |
| `KeyedBlocks` | 鍵が相異なる表。`entries()` で組の列を構築時の順序で返す。構築子は非公開 |
| `Application.apply` | 鍵で表を引く。`HashMap` による索引を使う |
| `Applied` | 適用の結果の `sealed` インターフェース |
| `Applied.Value` | 表にある鍵の値を持つ |
| `Applied.Residual` | 表に無い鍵を持つ |
| `Construction` | 構築の結果の `sealed` インターフェース |
| `Construction.Built` | 構築した表を持つ |
| `Construction.Duplicate` | 最初に重複した鍵を持つ |
| `Entry` | 鍵と値の組。どちらも `null` を許さない |

鍵は `equals` と `hashCode` を実装する型です。

## 使用例

```java
import java.util.List;
import neco.quotient.application.Applied;
import neco.quotient.application.Application;
import neco.quotient.application.Construction;
import neco.quotient.application.Entry;

class Example {
    static void run() {
        Construction<String, Integer> built = Application.keyedBlocksOf(
                List.of(new Entry<>("accepted", 1), new Entry<>("rejected", 2)));
        if (built instanceof Construction.Built<String, Integer> ok
                && Application.apply(ok.blocks(), "accepted") instanceof Applied.Value<String, Integer> value) {
            System.out.println(value.value());
        }
    }
}
```

## 最初に重複した鍵

組を先頭から順に見て、それより前に同じ鍵が現れている最初の組の鍵を返します。`a, b, b, a` の列では `b` を返します。Lean の `keyedBlocksOf` と同じ規則です。

## 検査

`application/java` のディレクトリで、次のコマンドを実行します。

```bash
javac -Xlint:all -Werror -d build/classes $(find src/main -name '*.java')
javac -Xlint:all -Werror -cp build/classes -d build/test-classes $(find src/test -name '*.java')
java -ea -cp build/classes:build/test-classes neco.quotient.application.ApplicationTest
```

## ライセンス

MIT
