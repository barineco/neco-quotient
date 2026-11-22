package neco.quotient.application;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

public final class ApplicationTest {

    private ApplicationTest() {
    }

    public static void main(String[] args) throws IOException {
        inputFilesAreInCanonicalForm();
        outcomesEqualLeanOutcomes();
        casesHaveUniqueNamesAndEveryOutcomeKind();
        presentKeyReturnsItsValue();
        absentKeyReturnsResidualWithTheKey();
        entriesKeepConstructionOrder();
        firstDuplicateInScanOrderIsReported();
        emptyTableReturnsResidual();
        System.out.println("application tests passed");
    }

    static void check(boolean condition, String message) {
        if (!condition) {
            throw new AssertionError(message);
        }
    }

    static void same(Object expected, Object actual, String message) {
        if (!expected.equals(actual)) {
            throw new AssertionError(message + ": expected " + expected + " but was " + actual);
        }
    }

    static Path corpusDir() {
        return Path.of("..", "..", "comparison", "quotient-application");
    }

    static String text(String name) throws IOException {
        return Files.readString(corpusDir().resolve(name), StandardCharsets.UTF_8);
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> rows(String name) throws IOException {
        return (List<Map<String, Object>>) (List<?>) TestJson.parse(text(name));
    }

    @SuppressWarnings("unchecked")
    static Map<String, Object> map(Object value) {
        return (Map<String, Object>) value;
    }

    static String canonical(Object value) {
        if (value == null) {
            return "null";
        }
        if (value instanceof Boolean || value instanceof Number) {
            return value.toString();
        }
        if (value instanceof String string) {
            StringBuilder out = new StringBuilder("\"");
            for (char c : string.toCharArray()) {
                if (c == '"') {
                    out.append("\\\"");
                } else if (c == '\\') {
                    out.append("\\\\");
                } else if (c < 0x20) {
                    out.append(String.format("\\u%04x", (int) c));
                } else {
                    out.append(c);
                }
            }
            return out.append('"').toString();
        }
        if (value instanceof List<?> items) {
            List<String> parts = new ArrayList<>();
            for (Object item : items) {
                parts.add(canonical(item));
            }
            return "[" + String.join(",", parts) + "]";
        }
        Map<?, ?> fields = (Map<?, ?>) value;
        List<String> keys = fields.keySet().stream().map(key -> (String) key).sorted().toList();
        List<String> parts = new ArrayList<>();
        for (String key : keys) {
            parts.add(canonical(key) + ":" + canonical(fields.get(key)));
        }
        return "{" + String.join(",", parts) + "}";
    }

    static Map<String, Object> object(Object... pairs) {
        Map<String, Object> fields = new LinkedHashMap<>();
        for (int i = 0; i < pairs.length; i += 2) {
            fields.put((String) pairs[i], pairs[i + 1]);
        }
        return fields;
    }

    static Map<String, Object> outcomeOf(Map<String, Object> row) {
        List<Entry<String, String>> entries = new ArrayList<>();
        for (Object item : (List<?>) row.get("entries")) {
            Map<String, Object> entry = map(item);
            entries.add(new Entry<>((String) entry.get("key"), (String) entry.get("value")));
        }
        Construction<String, String> built = Application.keyedBlocksOf(entries);
        return switch (built) {
            case Construction.Duplicate<String, String> duplicate -> object(
                    "name", row.get("name"),
                    "construction", object("kind", "duplicate", "key", duplicate.key()),
                    "application", null);
            case Construction.Built<String, String> ok -> {
                List<Object> wireEntries = new ArrayList<>();
                for (Entry<String, String> entry : ok.blocks().entries()) {
                    wireEntries.add(object("key", entry.key(), "value", entry.value()));
                }
                Applied<String, String> applied = Application.apply(ok.blocks(), (String) row.get("lookup"));
                Map<String, Object> wireApplied = switch (applied) {
                    case Applied.Value<String, String> value -> object("kind", "value", "value", value.value());
                    case Applied.Residual<String, String> residual -> object(
                            "kind", "residual", "key", residual.key());
                };
                yield object(
                        "name", row.get("name"),
                        "construction", object("kind", "ok", "entries", wireEntries),
                        "application", wireApplied);
            }
        };
    }

    static void inputFilesAreInCanonicalForm() throws IOException {
        for (String name : List.of("cases.json", "lean-outcomes.json")) {
            same(text(name), canonical(TestJson.parse(text(name))), name + " is canonical");
        }
    }

    static void outcomesEqualLeanOutcomes() throws IOException {
        List<Map<String, Object>> cases = rows("cases.json");
        List<Map<String, Object>> lean = rows("lean-outcomes.json");
        same(cases.size(), lean.size(), "case count");
        int differences = 0;
        for (int i = 0; i < cases.size(); i++) {
            if (!canonical(outcomeOf(cases.get(i))).equals(canonical(lean.get(i)))) {
                differences++;
            }
        }
        System.out.println("quotient-application compared=" + cases.size() + " diff=" + differences);
        check(differences == 0, "outcomes differ from the Lean outcomes");
    }

    static void casesHaveUniqueNamesAndEveryOutcomeKind() throws IOException {
        List<Map<String, Object>> cases = rows("cases.json");
        List<Map<String, Object>> lean = rows("lean-outcomes.json");
        Set<Object> names = new HashSet<>();
        for (int i = 0; i < cases.size(); i++) {
            check(names.add(cases.get(i).get("name")), "duplicate case name");
            same(cases.get(i).get("name"), lean.get(i).get("name"), "name order");
        }
        Set<String> kinds = new HashSet<>();
        for (Map<String, Object> row : lean) {
            String construction = (String) map(row.get("construction")).get("kind");
            kinds.add(row.get("application") == null
                    ? construction
                    : construction + "/" + map(row.get("application")).get("kind"));
        }
        same(Set.of("duplicate", "ok/value", "ok/residual"), kinds, "outcome kinds");
    }

    static Construction<String, Integer> build(String... keys) {
        List<Entry<String, Integer>> entries = new ArrayList<>();
        for (int i = 0; i < keys.length; i++) {
            entries.add(new Entry<>(keys[i], i));
        }
        return Application.keyedBlocksOf(entries);
    }

    static KeyedBlocks<String, Integer> built(String... keys) {
        return ((Construction.Built<String, Integer>) build(keys)).blocks();
    }

    static void presentKeyReturnsItsValue() {
        same(new Applied.Value<String, Integer>(1), Application.apply(built("a", "b", "c"), "b"), "value");
    }

    static void absentKeyReturnsResidualWithTheKey() {
        same(new Applied.Residual<String, Integer>("z"), Application.apply(built("a"), "z"), "residual");
    }

    static void entriesKeepConstructionOrder() {
        same(List.of(new Entry<>("c", 0), new Entry<>("a", 1), new Entry<>("b", 2)),
                built("c", "a", "b").entries(), "entries");
    }

    static void firstDuplicateInScanOrderIsReported() {
        same(new Construction.Duplicate<String, Integer>("b"), build("a", "b", "b", "a"), "duplicate");
    }

    static void emptyTableReturnsResidual() {
        same(new Applied.Residual<String, Integer>(""), Application.apply(built(), ""), "empty");
    }
}
