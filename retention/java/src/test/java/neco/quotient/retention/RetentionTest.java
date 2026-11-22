package neco.quotient.retention;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

public final class RetentionTest {

    private RetentionTest() {
    }

    public static void main(String[] args) throws IOException {
        inputFilesAreInCanonicalForm();
        outcomesEqualLeanOutcomes();
        outcomesByEqualLeanOutcomes();
        casesHaveUniqueNamesAndEveryDecisionKind();
        missingRecoverabilityIsRejectedBeforeAnyLiveReason();
        undeclaredIrrecoverableIsRejected();
        liveReasonsThenExternalReobservationFollowConditionOrder();
        observationReasonsFollowRemovalOrder();
        sourceWithPreservedRemovedObservationIsDematerialized();
        System.out.println("retention tests passed");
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
        return Path.of("..", "..", "comparison", "retention-judgment");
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

    @SuppressWarnings("unchecked")
    static List<String> strings(Object value) {
        return (List<String>) value;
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

    static Optional<Recoverability<String, String>> recoverabilityOf(Object wire) {
        if (wire == null) {
            return Optional.empty();
        }
        Map<String, Object> fields = map(wire);
        String kind = (String) fields.get("kind");
        return Optional.of(switch (kind) {
            case "source" -> new Recoverability.Source<String, String>((String) fields.get("key"));
            case "checkpoint" -> new Recoverability.Checkpoint<String, String>(
                    (String) fields.get("checkpoint"), (String) fields.get("witness"));
            case "replay" -> new Recoverability.Replay<String, String>((String) fields.get("derivation"));
            case "external_reobservation" -> new Recoverability.ExternalReobservation<String, String>();
            case "irrecoverable" -> new Recoverability.Irrecoverable<String, String>();
            default -> throw new IllegalArgumentException("unknown recoverability " + kind);
        });
    }

    static Map<String, Object> object(Object... pairs) {
        Map<String, Object> fields = new LinkedHashMap<>();
        for (int i = 0; i < pairs.length; i += 2) {
            fields.put((String) pairs[i], pairs[i + 1]);
        }
        return fields;
    }

    static Map<String, Object> recoverabilityJson(Recoverability<String, String> value) {
        return switch (value) {
            case Recoverability.Source<String, String> source -> object("kind", "source", "key", source.key());
            case Recoverability.Checkpoint<String, String> checkpoint -> object(
                    "kind", "checkpoint", "checkpoint", checkpoint.checkpoint(), "witness", checkpoint.witness());
            case Recoverability.Replay<String, String> replay -> object(
                    "kind", "replay", "derivation", replay.derivation());
            case Recoverability.ExternalReobservation<String, String> external -> object(
                    "kind", "external_reobservation");
            case Recoverability.Irrecoverable<String, String> irrecoverable -> object("kind", "irrecoverable");
        };
    }

    static Map<String, Object> reasonJson(RetentionReason<String, String, String> reason) {
        return switch (reason) {
            case RetentionReason.ActiveBasis<String, String, String> r -> object(
                    "kind", "active_basis", "value", r.basis());
            case RetentionReason.BranchRoot<String, String, String> r -> object(
                    "kind", "branch_root", "value", r.target());
            case RetentionReason.FutureUse<String, String, String> r -> object(
                    "kind", "future_use", "value", r.target());
            case RetentionReason.OutstandingEffect<String, String, String> r -> object(
                    "kind", "outstanding_effect", "value", r.target());
            case RetentionReason.OutstandingSignal<String, String, String> r -> object(
                    "kind", "outstanding_signal", "value", r.target());
            case RetentionReason.ExternalReobservation<String, String, String> r -> object(
                    "kind", "external_reobservation");
            case RetentionReason.ObservationNotPreserved<String, String, String> r -> object(
                    "kind", "observation_not_preserved", "value", r.observation());
        };
    }

    static Map<String, Object> decisionJson(ErasureDecision<String, String, String, String, String> decision) {
        return switch (decision) {
            case ErasureDecision.Dematerialize<String, String, String, String, String> d -> object(
                    "kind", "dematerialize",
                    "witness", object(
                            "target", d.witness().target(),
                            "recoverability", recoverabilityJson(d.witness().recoverability()),
                            "removed_observations", d.witness().removedObservations()));
            case ErasureDecision.Retain<String, String, String, String, String> d -> object(
                    "kind", "retain",
                    "reasons", d.reasons().stream().map(RetentionTest::reasonJson).toList());
            case ErasureDecision.Rejected<String, String, String, String, String> d -> object(
                    "kind", "rejected",
                    "missing", d.missing() == MissingInput.RECOVERABILITY_UNKNOWN
                            ? "recoverability_unknown"
                            : "removed_observations_undeclared");
        };
    }

    static Map<String, Object> outcomeOf(Map<String, Object> row) {
        Map<String, Object> request = map(row.get("request"));
        Map<String, Object> live = map(row.get("live"));
        ErasureDecision<String, String, String, String, String> decision = Retention.judgeErasure(
                new ErasureRequest<String, String, String>(
                        (String) request.get("target"),
                        Optional.ofNullable((String) request.get("target_basis")),
                        strings(request.get("removed_observations")),
                        strings(request.get("preserved_observations"))),
                new LiveSet<String, String>(
                        strings(live.get("active_bases")),
                        strings(live.get("branch_roots")),
                        strings(live.get("future_uses")),
                        strings(live.get("outstanding_effects")),
                        strings(live.get("outstanding_signals"))),
                recoverabilityOf(row.get("recoverability")));
        return object("name", row.get("name"), "decision", decisionJson(decision));
    }

    static Map<String, Object> outcomeByOf(Map<String, Object> row) {
        Map<String, Object> request = map(row.get("request"));
        Map<String, Object> live = map(row.get("live"));
        Set<String> activeBases = new HashSet<>(strings(live.get("active_bases")));
        Set<String> branchRoots = new HashSet<>(strings(live.get("branch_roots")));
        Set<String> futureUses = new HashSet<>(strings(live.get("future_uses")));
        Set<String> outstandingEffects = new HashSet<>(strings(live.get("outstanding_effects")));
        Set<String> outstandingSignals = new HashSet<>(strings(live.get("outstanding_signals")));
        ErasureDecision<String, String, String, String, String> decision = Retention.judgeErasureBy(
                new ErasureRequest<String, String, String>(
                        (String) request.get("target"),
                        Optional.ofNullable((String) request.get("target_basis")),
                        strings(request.get("removed_observations")),
                        strings(request.get("preserved_observations"))),
                new LiveMembership<String, String>(
                        activeBases::contains,
                        branchRoots::contains,
                        futureUses::contains,
                        outstandingEffects::contains,
                        outstandingSignals::contains),
                recoverabilityOf(row.get("recoverability")));
        return object("name", row.get("name"), "decision", decisionJson(decision));
    }

    static void outcomesByEqualLeanOutcomes() throws IOException {
        List<Map<String, Object>> cases = rows("cases.json");
        List<Map<String, Object>> lean = rows("lean-outcomes.json");
        same(cases.size(), lean.size(), "row count");
        int differences = 0;
        for (int i = 0; i < cases.size(); i++) {
            if (!canonical(outcomeByOf(cases.get(i))).equals(canonical(lean.get(i)))) {
                differences++;
            }
        }
        System.err.println("retention-judgment-by compared=" + cases.size() + " diff=" + differences);
        same(0, differences, "differences from the Lean outcomes");
    }

    static void inputFilesAreInCanonicalForm() throws IOException {
        for (String name : List.of("cases.json", "lean-outcomes.json")) {
            same(text(name), canonical(TestJson.parse(text(name))), name + " is canonical");
        }
    }

    static void outcomesEqualLeanOutcomes() throws IOException {
        List<Map<String, Object>> cases = rows("cases.json");
        List<Map<String, Object>> lean = rows("lean-outcomes.json");
        same(cases.size(), lean.size(), "row count");
        int differences = 0;
        for (int i = 0; i < cases.size(); i++) {
            if (!canonical(outcomeOf(cases.get(i))).equals(canonical(lean.get(i)))) {
                differences++;
            }
        }
        System.err.println("retention-judgment compared=" + cases.size() + " diff=" + differences);
        same(0, differences, "differences from the Lean outcomes");
    }

    static void casesHaveUniqueNamesAndEveryDecisionKind() throws IOException {
        List<Map<String, Object>> cases = rows("cases.json");
        List<Map<String, Object>> lean = rows("lean-outcomes.json");
        Set<Object> names = new HashSet<>();
        Set<Object> kinds = new HashSet<>();
        for (int i = 0; i < cases.size(); i++) {
            check(names.add(cases.get(i).get("name")), "unique name");
            same(cases.get(i).get("name"), lean.get(i).get("name"), "name order");
            kinds.add(map(lean.get(i).get("decision")).get("kind"));
        }
        same(Set.of("dematerialize", "retain", "rejected"), kinds, "decision kinds");
    }

    static LiveSet<String, String> emptyLive() {
        return new LiveSet<>(List.of(), List.of(), List.of(), List.of(), List.of());
    }

    static ErasureRequest<String, String, String> request(
            Optional<String> basis, List<String> removed, List<String> preserved) {
        return new ErasureRequest<>("t", basis, removed, preserved);
    }

    static void missingRecoverabilityIsRejectedBeforeAnyLiveReason() {
        LiveSet<String, String> live = new LiveSet<>(List.of("b"), List.of("t"), List.of("t"), List.of("t"), List.of("t"));
        same(new ErasureDecision.Rejected<String, String, String, String, String>(MissingInput.RECOVERABILITY_UNKNOWN),
                Retention.<String, String, String, String, String>judgeErasure(
                        request(Optional.of("b"), List.of(), List.of()), live, Optional.empty()),
                "missing recoverability");
    }

    static void undeclaredIrrecoverableIsRejected() {
        same(new ErasureDecision.Rejected<String, String, String, String, String>(
                        MissingInput.REMOVED_OBSERVATIONS_UNDECLARED),
                Retention.<String, String, String, String, String>judgeErasure(
                        request(Optional.empty(), List.of(), List.of("a")), emptyLive(),
                        Optional.of(new Recoverability.Irrecoverable<>())),
                "undeclared irrecoverable");
    }

    static void liveReasonsThenExternalReobservationFollowConditionOrder() {
        LiveSet<String, String> live = new LiveSet<>(List.of("x", "b"), List.of("t"), List.of("t"), List.of("t"), List.of("t"));
        ErasureDecision<String, String, String, String, String> decision = Retention.judgeErasure(
                request(Optional.of("b"), List.of(), List.of()), live,
                Optional.<Recoverability<String, String>>of(new Recoverability.ExternalReobservation<>()));
        same(new ErasureDecision.Retain<String, String, String, String, String>(List.of(
                new RetentionReason.ActiveBasis<>("b"),
                new RetentionReason.BranchRoot<>("t"),
                new RetentionReason.FutureUse<>("t"),
                new RetentionReason.OutstandingEffect<>("t"),
                new RetentionReason.OutstandingSignal<>("t"),
                new RetentionReason.ExternalReobservation<>())), decision, "condition order");
    }

    static void observationReasonsFollowRemovalOrder() {
        ErasureDecision<String, String, String, String, String> decision = Retention.judgeErasure(
                request(Optional.empty(), List.of("a", "c", "a"), List.of("a")), emptyLive(),
                Optional.<Recoverability<String, String>>of(new Recoverability.Irrecoverable<>()));
        same(new ErasureDecision.Retain<String, String, String, String, String>(List.of(
                new RetentionReason.ObservationNotPreserved<>("a"),
                new RetentionReason.ObservationNotPreserved<>("a"))), decision, "removal order");
    }

    static void sourceWithPreservedRemovedObservationIsDematerialized() {
        ErasureDecision<String, String, String, String, String> decision = Retention.judgeErasure(
                request(Optional.empty(), List.of("a"), List.of("a")), emptyLive(),
                Optional.<Recoverability<String, String>>of(new Recoverability.Source<>("ref")));
        same(new ErasureDecision.Dematerialize<String, String, String, String, String>(
                new DematerializeWitness<>("t", new Recoverability.Source<String, String>("ref"), List.of("a"))),
                decision, "dematerialized");
    }
}
