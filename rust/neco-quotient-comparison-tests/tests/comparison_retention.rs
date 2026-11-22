use neco_quotient_encoding::{canonical_bytes, decode_canonical, JsonValue};
use neco_quotient_retention::{
    judge_erasure, judge_erasure_by, ErasureDecision, ErasureRequest, LiveFns, LiveSet,
    MissingInput, Recoverability, RetentionReason,
};

type Decision = ErasureDecision<String, String, String, String, String>;

const CASES: &[u8] = include_bytes!("../../../comparison/retention-judgment/cases.json");
const LEAN_OUTCOMES: &[u8] =
    include_bytes!("../../../comparison/retention-judgment/lean-outcomes.json");

fn field<'a>(object: &'a JsonValue, key: &str) -> &'a JsonValue {
    object
        .get(key)
        .unwrap_or_else(|| panic!("missing field {key}"))
}

fn text(value: &JsonValue) -> String {
    value.as_str().expect("the value is a string").to_string()
}

fn string(value: &str) -> JsonValue {
    JsonValue::String(value.to_string())
}

fn strings(value: &JsonValue) -> Vec<String> {
    value
        .as_array()
        .expect("the value is an array")
        .iter()
        .map(text)
        .collect()
}

fn strings_json(values: &[String]) -> JsonValue {
    JsonValue::Array(values.iter().map(|value| string(value)).collect())
}

fn object(fields: Vec<(&str, JsonValue)>) -> JsonValue {
    JsonValue::Object(
        fields
            .into_iter()
            .map(|(key, value)| (key.to_string(), value))
            .collect(),
    )
}

fn rows(bytes: &[u8]) -> Vec<JsonValue> {
    decode_canonical(bytes)
        .expect("the file is in canonical form")
        .as_array()
        .expect("the root is an array")
        .to_vec()
}

fn recoverability_of(wire: &JsonValue) -> Option<Recoverability<String, String>> {
    if wire.is_null() {
        return None;
    }
    Some(match text(field(wire, "kind")).as_str() {
        "source" => Recoverability::Source(text(field(wire, "key"))),
        "checkpoint" => Recoverability::Checkpoint {
            checkpoint: text(field(wire, "checkpoint")),
            witness: text(field(wire, "witness")),
        },
        "replay" => Recoverability::Replay {
            derivation: text(field(wire, "derivation")),
        },
        "external_reobservation" => Recoverability::ExternalReobservation,
        "irrecoverable" => Recoverability::Irrecoverable,
        kind => panic!("unknown recoverability {kind}"),
    })
}

fn recoverability_json(value: &Recoverability<String, String>) -> JsonValue {
    match value {
        Recoverability::Source(key) => {
            object(vec![("kind", string("source")), ("key", string(key))])
        }
        Recoverability::Checkpoint {
            checkpoint,
            witness,
        } => object(vec![
            ("kind", string("checkpoint")),
            ("checkpoint", string(checkpoint)),
            ("witness", string(witness)),
        ]),
        Recoverability::Replay { derivation } => object(vec![
            ("kind", string("replay")),
            ("derivation", string(derivation)),
        ]),
        Recoverability::ExternalReobservation => {
            object(vec![("kind", string("external_reobservation"))])
        }
        Recoverability::Irrecoverable => object(vec![("kind", string("irrecoverable"))]),
    }
}

fn reason_json(reason: &RetentionReason<String, String, String>) -> JsonValue {
    let valued =
        |kind: &str, value: &String| object(vec![("kind", string(kind)), ("value", string(value))]);
    match reason {
        RetentionReason::ActiveBasis(basis) => valued("active_basis", basis),
        RetentionReason::BranchRoot(target) => valued("branch_root", target),
        RetentionReason::FutureUse(target) => valued("future_use", target),
        RetentionReason::OutstandingEffect(target) => valued("outstanding_effect", target),
        RetentionReason::OutstandingSignal(target) => valued("outstanding_signal", target),
        RetentionReason::ExternalReobservation => {
            object(vec![("kind", string("external_reobservation"))])
        }
        RetentionReason::ObservationNotPreserved(observation) => {
            valued("observation_not_preserved", observation)
        }
    }
}

fn decision_json(decision: &Decision) -> JsonValue {
    match decision {
        ErasureDecision::Dematerialize(witness) => object(vec![
            ("kind", string("dematerialize")),
            (
                "witness",
                object(vec![
                    ("target", string(&witness.target)),
                    (
                        "recoverability",
                        recoverability_json(&witness.recoverability),
                    ),
                    (
                        "removed_observations",
                        strings_json(&witness.removed_observations),
                    ),
                ]),
            ),
        ]),
        ErasureDecision::Retain(reasons) => object(vec![
            ("kind", string("retain")),
            (
                "reasons",
                JsonValue::Array(reasons.iter().map(reason_json).collect()),
            ),
        ]),
        ErasureDecision::Rejected(missing) => object(vec![
            ("kind", string("rejected")),
            (
                "missing",
                string(match missing {
                    MissingInput::RecoverabilityUnknown => "recoverability_unknown",
                    MissingInput::RemovedObservationsUndeclared => {
                        "removed_observations_undeclared"
                    }
                }),
            ),
        ]),
    }
}

fn request_of(row: &JsonValue) -> ErasureRequest<String, String, String> {
    let request = field(row, "request");
    let target_basis = field(request, "target_basis");
    ErasureRequest {
        target: text(field(request, "target")),
        target_basis: if target_basis.is_null() {
            None
        } else {
            Some(text(target_basis))
        },
        removed_observations: strings(field(request, "removed_observations")),
        preserved_observations: strings(field(request, "preserved_observations")),
    }
}

fn outcome_of(row: &JsonValue) -> JsonValue {
    let live = field(row, "live");
    let decision = judge_erasure(
        request_of(row),
        &LiveSet {
            active_bases: strings(field(live, "active_bases")),
            branch_roots: strings(field(live, "branch_roots")),
            future_uses: strings(field(live, "future_uses")),
            outstanding_effects: strings(field(live, "outstanding_effects")),
            outstanding_signals: strings(field(live, "outstanding_signals")),
        },
        recoverability_of(field(row, "recoverability")),
    );
    object(vec![
        ("name", string(&text(field(row, "name")))),
        ("decision", decision_json(&decision)),
    ])
}

fn outcome_by_of(row: &JsonValue) -> JsonValue {
    let live = field(row, "live");
    let active_bases = strings(field(live, "active_bases"));
    let branch_roots = strings(field(live, "branch_roots"));
    let future_uses = strings(field(live, "future_uses"));
    let outstanding_effects = strings(field(live, "outstanding_effects"));
    let outstanding_signals = strings(field(live, "outstanding_signals"));
    let membership = LiveFns {
        active_basis: |basis: &String| active_bases.contains(basis),
        branch_root: |target: &String| branch_roots.contains(target),
        future_use: |target: &String| future_uses.contains(target),
        outstanding_effect: |target: &String| outstanding_effects.contains(target),
        outstanding_signal: |target: &String| outstanding_signals.contains(target),
    };
    let decision = judge_erasure_by(
        request_of(row),
        &membership,
        recoverability_of(field(row, "recoverability")),
    );
    object(vec![
        ("name", string(&text(field(row, "name")))),
        ("decision", decision_json(&decision)),
    ])
}

fn bytes_of(value: &JsonValue) -> Vec<u8> {
    canonical_bytes(value).expect("the value has canonical bytes")
}

#[test]
fn outcomes_equal_lean_outcomes() {
    let cases = rows(CASES);
    let lean = rows(LEAN_OUTCOMES);
    assert_eq!(cases.len(), lean.len());
    let differences = cases
        .iter()
        .zip(lean.iter())
        .filter(|(case, expected)| bytes_of(&outcome_of(case)) != bytes_of(expected))
        .count();
    println!(
        "retention-judgment compared={} diff={}",
        cases.len(),
        differences
    );
    assert_eq!(differences, 0);
    let computed: Vec<JsonValue> = cases.iter().map(outcome_of).collect();
    assert_eq!(bytes_of(&JsonValue::Array(computed)), LEAN_OUTCOMES);
}

#[test]
fn outcomes_by_equal_lean_outcomes() {
    let cases = rows(CASES);
    let lean = rows(LEAN_OUTCOMES);
    assert_eq!(cases.len(), lean.len());
    let differences = cases
        .iter()
        .zip(lean.iter())
        .filter(|(case, expected)| bytes_of(&outcome_by_of(case)) != bytes_of(expected))
        .count();
    println!(
        "retention-judgment-by compared={} diff={}",
        cases.len(),
        differences
    );
    assert_eq!(differences, 0);
    let computed: Vec<JsonValue> = cases.iter().map(outcome_by_of).collect();
    assert_eq!(bytes_of(&JsonValue::Array(computed)), LEAN_OUTCOMES);
}

#[test]
fn cases_have_unique_names_and_every_decision_kind() {
    let cases = rows(CASES);
    let lean = rows(LEAN_OUTCOMES);
    let mut names: Vec<String> = cases.iter().map(|row| text(field(row, "name"))).collect();
    let lean_names = names.clone();
    names.sort();
    names.dedup();
    assert_eq!(names.len(), cases.len());
    assert_eq!(
        lean_names,
        lean.iter()
            .map(|row| text(field(row, "name")))
            .collect::<Vec<_>>()
    );
    let mut kinds: Vec<String> = lean
        .iter()
        .map(|row| text(field(field(row, "decision"), "kind")))
        .collect();
    kinds.sort();
    kinds.dedup();
    assert_eq!(kinds, vec!["dematerialize", "rejected", "retain"]);
}
