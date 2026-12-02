use std::collections::BTreeMap;
use std::error::Error;
use std::fmt;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Arc;

use neco_quotient_certificate::{
    Certificate, Condition, DigestScope as CoreDigestScope, Expected, Mismatch, ProjectionDigest,
    ProjectionDigests, ResidualSet, Rule, RuleTable, SourceRef, Status,
};
use neco_quotient_encoding::{
    canonical_bytes, decode_and_admit, decode_certificate, normalize_residuals, sha256_hex,
    CertificateWire, DigestScope, EncodingCondition, EncodingFailure, JsonValue,
    ProjectionDigestWire, SourceRefWire, WireAdmissionFailure, WireCertificateCodec,
    WireCertificateField, WireDecodeFailure,
};

#[derive(Debug, Clone, PartialEq, Eq)]
struct CodecError(&'static str);

impl fmt::Display for CodecError {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        formatter.write_str(self.0)
    }
}

impl Error for CodecError {}

#[derive(Debug, Clone, PartialEq, Eq)]
struct NonDisplayProvenance {
    trace_id: u64,
}

#[derive(Default)]
struct CountingCodec {
    calls: AtomicUsize,
}

impl CountingCodec {
    fn call_count(&self) -> usize {
        self.calls.load(Ordering::SeqCst)
    }
}

impl WireCertificateCodec for CountingCodec {
    type SourceIdentity = String;
    type SourceRevision = u64;
    type Coordinate = u32;
    type Observations = Vec<String>;
    type Residual = u16;
    type Evidence = String;
    type Error = CodecError;

    fn decode_source(
        &self,
        wire: &SourceRefWire,
    ) -> Result<SourceRef<Self::SourceIdentity, Self::SourceRevision>, Self::Error> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        let revision = wire
            .revision
            .parse::<u64>()
            .map_err(|_| CodecError("invalid revision"))?;
        if wire.identity.is_empty() {
            return Err(CodecError("empty identity"));
        }
        Ok(SourceRef {
            identity: wire.identity.clone(),
            revision,
        })
    }

    fn decode_coordinate(&self, value: &JsonValue) -> Result<Self::Coordinate, Self::Error> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        let text = value
            .as_str()
            .ok_or(CodecError("coordinate must be string"))?;
        text.parse::<u32>()
            .map_err(|_| CodecError("coordinate must be u32"))
    }

    fn decode_observations(&self, value: &JsonValue) -> Result<Self::Observations, Self::Error> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        let items = value
            .as_array()
            .ok_or(CodecError("observations must be array"))?;
        items
            .iter()
            .map(|item| {
                item.as_str()
                    .map(str::to_string)
                    .ok_or(CodecError("observation entry must be string"))
            })
            .collect()
    }

    fn decode_residual(&self, value: &JsonValue) -> Result<Self::Residual, Self::Error> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        let text = value
            .as_str()
            .ok_or(CodecError("residual must be string"))?;
        text.parse::<u16>()
            .map_err(|_| CodecError("residual must be u16"))
    }

    fn decode_evidence(&self, value: &JsonValue) -> Result<Self::Evidence, Self::Error> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        let text = value
            .as_str()
            .ok_or(CodecError("evidence must be string"))?;
        if text.is_empty() {
            return Err(CodecError("empty evidence"));
        }
        Ok(text.to_string())
    }
}

struct CountingRule {
    calls: Arc<AtomicUsize>,
}

impl CountingRule {
    fn compute_digests(
        source: &SourceRef<String, u64>,
        coordinate: &u32,
        observations: &[String],
        evidence: &str,
    ) -> ProjectionDigests {
        let payload = JsonValue::Object(vec![
            (
                "coordinate".to_string(),
                JsonValue::String(coordinate.to_string()),
            ),
            ("evidence".to_string(), JsonValue::String(evidence.into())),
            (
                "observations".to_string(),
                JsonValue::Array(
                    observations
                        .iter()
                        .cloned()
                        .map(JsonValue::String)
                        .collect(),
                ),
            ),
            (
                "source".to_string(),
                JsonValue::String(format!("{}@{}", source.identity, source.revision)),
            ),
        ]);
        let bytes = canonical_bytes(&payload).expect("canonical payload");
        let digest = sha256_hex(&bytes).expect("sha256");
        BTreeMap::from([
            (
                "cross".to_string(),
                ProjectionDigest {
                    digest: digest.clone(),
                    scope: DigestScope::CrossLanguage("sha256-v1".to_string()),
                },
            ),
            (
                "local".to_string(),
                ProjectionDigest {
                    digest,
                    scope: DigestScope::WithinRuntime("rust-runtime".to_string()),
                },
            ),
        ])
    }
}

impl Rule<String, u64, u32, Vec<String>, String> for CountingRule {
    fn recompute(
        &self,
        source: &SourceRef<String, u64>,
        coordinate: &u32,
        observations: &Vec<String>,
        evidence: &String,
    ) -> ProjectionDigests {
        self.calls.fetch_add(1, Ordering::SeqCst);
        Self::compute_digests(source, coordinate, observations, evidence)
    }
}

fn make_rule_table(calls: Arc<AtomicUsize>) -> RuleTable<String, u64, u32, Vec<String>, String> {
    let rule: Box<dyn Rule<String, u64, u32, Vec<String>, String> + Send + Sync> =
        Box::new(CountingRule { calls });
    RuleTable::new(vec![("rule@1".to_string(), rule)]).expect("unique revisions")
}

fn valid_wire_and_expected() -> (
    CertificateWire,
    Expected<String, u64, u32, Vec<String>, u16>,
) {
    let source = SourceRef {
        identity: "doc-alpha".to_string(),
        revision: 42,
    };
    let observations = vec!["obs-a".to_string(), "obs-b".to_string()];
    let digests = CountingRule::compute_digests(&source, &7, &observations, "proof-data");
    let residuals = normalize_residuals(vec![
        JsonValue::String("20".to_string()),
        JsonValue::String("10".to_string()),
    ])
    .expect("normalized residuals");
    let wire = CertificateWire {
        rule_revision: "rule@1".to_string(),
        source: SourceRefWire {
            identity: "doc-alpha".to_string(),
            revision: "42".to_string(),
        },
        coordinate: JsonValue::String("7".to_string()),
        digests,
        residuals,
        observations: JsonValue::Array(
            observations
                .iter()
                .cloned()
                .map(JsonValue::String)
                .collect(),
        ),
        evidence: JsonValue::String("proof-data".to_string()),
    };
    let expected = Expected {
        rule_revision: "rule@1".to_string(),
        source,
        coordinate: 7,
        observations,
        residuals: ResidualSet::new([10_u16, 20_u16]),
    };
    (wire, expected)
}

#[test]
fn unified_wire_types_are_compile_time_identical_to_certificate_types() {
    fn identity_scope(value: DigestScope) -> CoreDigestScope {
        value
    }
    fn identity_digest(value: ProjectionDigestWire) -> ProjectionDigest {
        value
    }
    fn identity_source(value: SourceRefWire) -> SourceRef<String, String> {
        value
    }

    let scope = identity_scope(DigestScope::WithinRuntime("r".into()));
    let digest = identity_digest(ProjectionDigestWire {
        digest: "a".repeat(64),
        scope,
    });
    let source = identity_source(SourceRefWire {
        identity: "id".into(),
        revision: "rev".into(),
    });
    assert_eq!(digest.digest.len(), 64);
    assert_eq!(source.identity, "id");
}

#[test]
fn decode_certificate_and_decode_and_admit_roundtrip_and_survive_table_drop() {
    let (wire, expected) = valid_wire_and_expected();
    let bytes = wire.canonical_bytes().expect("canonical bytes");
    let codec = CountingCodec::default();

    let decoded: Certificate<String, u64, u32, Vec<String>, u16, String> =
        decode_certificate(&bytes, &codec).expect("standalone decode_certificate");
    assert_eq!(decoded.rule_revision, "rule@1");
    assert_eq!(
        decoded.source,
        SourceRef {
            identity: "doc-alpha".to_string(),
            revision: 42,
        }
    );
    assert_eq!(decoded.coordinate, 7);
    assert_eq!(decoded.observations, vec!["obs-a", "obs-b"]);
    assert_eq!(decoded.residuals, ResidualSet::new([20_u16, 10_u16]));
    assert_eq!(decoded.evidence, "proof-data");
    assert_eq!(decoded.digests.len(), 2);
    assert_eq!(
        decoded.digests["cross"].scope,
        DigestScope::CrossLanguage("sha256-v1".to_string())
    );
    assert_eq!(
        decoded.digests["local"].scope,
        DigestScope::WithinRuntime("rust-runtime".to_string())
    );

    let rule_calls = Arc::new(AtomicUsize::new(0));
    let provenance = NonDisplayProvenance { trace_id: 99 };
    let checked = {
        let table = make_rule_table(Arc::clone(&rule_calls));
        decode_and_admit(&bytes, &codec, &table, expected.clone(), provenance.clone())
            .expect("decode_and_admit succeeds")
    };
    assert_eq!(rule_calls.load(Ordering::SeqCst), 1);
    assert_eq!(checked.certificate(), &decoded);
    assert_eq!(checked.expected(), &expected);
    assert_eq!(checked.recomputed(), &decoded.digests);
    assert_eq!(checked.rule_revision(), "rule@1");
    assert_eq!(checked.source(), &decoded.source);
    assert_eq!(checked.provenance(), &provenance);
    let cloned = checked.clone();
    assert_eq!(checked, cloned);
    let (cert, exp, recomputed, prov) = cloned.into_parts();
    assert_eq!(cert, decoded);
    assert_eq!(exp, expected);
    assert_eq!(recomputed, decoded.digests);
    assert_eq!(prov, provenance);
    assert_eq!(checked.into_certificate(), decoded);
}

#[test]
fn non_canonical_json_and_from_value_failure_short_circuit_codec_and_rule() {
    let (wire, expected) = valid_wire_and_expected();
    let canonical = wire.canonical_bytes().expect("canonical bytes");
    let mut non_canonical = b" ".to_vec();
    non_canonical.extend_from_slice(&canonical);

    let codec = CountingCodec::default();
    let rule_calls = Arc::new(AtomicUsize::new(0));
    let table = make_rule_table(Arc::clone(&rule_calls));
    let prov = NonDisplayProvenance { trace_id: 1 };

    let err = decode_and_admit(
        &non_canonical,
        &codec,
        &table,
        expected.clone(),
        prov.clone(),
    )
    .unwrap_err();
    assert_eq!(codec.call_count(), 0);
    assert_eq!(rule_calls.load(Ordering::SeqCst), 0);
    assert_eq!(err.provenance(), &prov);
    assert!(!err.to_string().is_empty());
    let decode_source = err
        .source()
        .expect("WireAdmissionFailure::Decode source")
        .downcast_ref::<WireDecodeFailure<CodecError>>()
        .expect("outer source is WireDecodeFailure");
    let encoding_source = decode_source
        .source()
        .expect("WireDecodeFailure::Encoding source")
        .downcast_ref::<EncodingFailure>()
        .expect("inner source is EncodingFailure");
    match &err {
        WireAdmissionFailure::Decode {
            failure: failure @ WireDecodeFailure::Encoding(enc),
            ..
        } => {
            assert_eq!(decode_source, failure);
            assert_eq!(encoding_source, enc);
        }
        other => panic!("unexpected failure: {other:?}"),
    }

    let unnormalized_residuals_value = JsonValue::Object(vec![
        ("coordinate".into(), JsonValue::String("7".into())),
        ("digests".into(), JsonValue::Object(vec![])),
        ("evidence".into(), JsonValue::String("proof-data".into())),
        (
            "observations".into(),
            JsonValue::Array(vec![JsonValue::String("obs-a".into())]),
        ),
        (
            "residuals".into(),
            JsonValue::Array(vec![
                JsonValue::String("20".into()),
                JsonValue::String("10".into()),
            ]),
        ),
        ("rule_revision".into(), JsonValue::String("rule@1".into())),
        (
            "source".into(),
            JsonValue::Object(vec![
                ("identity".into(), JsonValue::String("doc-alpha".into())),
                ("revision".into(), JsonValue::String("42".into())),
            ]),
        ),
    ]);
    let unnormalized_bytes = canonical_bytes(&unnormalized_residuals_value).expect("canonical");
    let from_value_err = decode_and_admit(
        &unnormalized_bytes,
        &codec,
        &table,
        expected,
        NonDisplayProvenance { trace_id: 2 },
    )
    .unwrap_err();
    assert_eq!(codec.call_count(), 0);
    assert_eq!(rule_calls.load(Ordering::SeqCst), 0);
    assert_eq!(
        from_value_err.provenance(),
        &NonDisplayProvenance { trace_id: 2 }
    );
    assert!(!from_value_err.to_string().is_empty());
    let inner = from_value_err
        .source()
        .expect("from_value failure source")
        .downcast_ref::<WireDecodeFailure<CodecError>>()
        .expect("outer source is WireDecodeFailure");
    let encoding_inner = inner
        .source()
        .expect("from_value encoding source")
        .downcast_ref::<EncodingFailure>()
        .expect("inner source is EncodingFailure");
    match &from_value_err {
        WireAdmissionFailure::Decode {
            failure: failure @ WireDecodeFailure::Encoding(enc),
            ..
        } => {
            assert_eq!(inner, failure);
            assert_eq!(encoding_inner, enc);
            assert!(matches!(
                enc.condition,
                EncodingCondition::ResidualsNotNormalized { .. }
            ));
        }
        other => panic!("unexpected failure: {other:?}"),
    }
}

#[test]
fn codec_failures_cover_every_field_fixed_order_short_circuit_and_error_source() {
    let (base_wire, expected) = valid_wire_and_expected();

    let mut bad_source = base_wire.clone();
    bad_source.source.revision = "not-a-number".to_string();
    bad_source.coordinate = JsonValue::String("bad".to_string());
    bad_source.observations = JsonValue::Null;
    bad_source.evidence = JsonValue::String(String::new());

    let mut bad_coordinate = base_wire.clone();
    bad_coordinate.coordinate = JsonValue::String("bad".to_string());
    bad_coordinate.observations = JsonValue::Null;
    bad_coordinate.evidence = JsonValue::String(String::new());

    let mut bad_observations = base_wire.clone();
    bad_observations.observations = JsonValue::Null;
    bad_observations.evidence = JsonValue::String(String::new());

    let mut bad_residual_0 = base_wire.clone();
    bad_residual_0.residuals = normalize_residuals(vec![
        JsonValue::String("20".to_string()),
        JsonValue::String("10".to_string()),
        JsonValue::String("00bad".to_string()),
    ])
    .expect("normalized");
    bad_residual_0.evidence = JsonValue::String(String::new());

    let mut bad_residual_1 = base_wire.clone();
    bad_residual_1.residuals = normalize_residuals(vec![
        JsonValue::String("10".to_string()),
        JsonValue::String("999999".to_string()),
    ])
    .expect("normalized");
    bad_residual_1.evidence = JsonValue::String(String::new());

    let mut bad_evidence = base_wire.clone();
    bad_evidence.evidence = JsonValue::String(String::new());

    let cases = [
        (
            bad_source,
            WireCertificateField::Source,
            "source",
            1_usize,
            CodecError("invalid revision"),
        ),
        (
            bad_coordinate,
            WireCertificateField::Coordinate,
            "coordinate",
            2_usize,
            CodecError("coordinate must be u32"),
        ),
        (
            bad_observations,
            WireCertificateField::Observations,
            "observations",
            3_usize,
            CodecError("observations must be array"),
        ),
        (
            bad_residual_0,
            WireCertificateField::Residual { index: 0 },
            "residuals[0]",
            4_usize,
            CodecError("residual must be u16"),
        ),
        (
            bad_residual_1,
            WireCertificateField::Residual { index: 1 },
            "residuals[1]",
            5_usize,
            CodecError("residual must be u16"),
        ),
        (
            bad_evidence,
            WireCertificateField::Evidence,
            "evidence",
            6_usize,
            CodecError("empty evidence"),
        ),
    ];

    for (index, (wire, expected_field, expected_label, expected_codec_calls, expected_codec_err)) in
        cases.into_iter().enumerate()
    {
        let bytes = wire.canonical_bytes().expect("canonical bytes");
        let codec = CountingCodec::default();
        let rule_calls = Arc::new(AtomicUsize::new(0));
        let table = make_rule_table(Arc::clone(&rule_calls));
        let prov = NonDisplayProvenance {
            trace_id: 100 + index as u64,
        };

        let err =
            decode_and_admit(&bytes, &codec, &table, expected.clone(), prov.clone()).unwrap_err();
        assert_eq!(rule_calls.load(Ordering::SeqCst), 0);
        assert_eq!(codec.call_count(), expected_codec_calls);
        assert_eq!(err.provenance(), &prov);
        assert_eq!(expected_field.to_string(), expected_label);
        assert!(err.to_string().contains(expected_label));
        let decode_err = err
            .source()
            .expect("Decode source")
            .downcast_ref::<WireDecodeFailure<CodecError>>()
            .expect("outer source is WireDecodeFailure");
        let codec_err = decode_err
            .source()
            .expect("Codec source")
            .downcast_ref::<CodecError>()
            .expect("inner source is CodecError");
        assert_eq!(codec_err, &expected_codec_err);
        match &err {
            WireAdmissionFailure::Decode {
                failure:
                    failure @ WireDecodeFailure::Codec {
                        operation,
                        field,
                        source,
                    },
                provenance,
            } => {
                assert_eq!(decode_err, failure);
                assert_eq!(*operation, "decode_certificate");
                assert_eq!(*field, expected_field);
                assert_eq!(source, &expected_codec_err);
                assert_eq!(provenance, &prov);
            }
            other => panic!("unexpected failure: {other:?}"),
        }
    }
}

#[test]
fn tampered_certificate_returns_admission_mismatch_with_provenance_and_source() {
    let (mut wire, expected) = valid_wire_and_expected();
    wire.evidence = JsonValue::String("tampered-proof".to_string());
    let bytes = wire.canonical_bytes().expect("canonical bytes");

    let codec = CountingCodec::default();
    let rule_calls = Arc::new(AtomicUsize::new(0));
    let table = make_rule_table(Arc::clone(&rule_calls));
    let prov = NonDisplayProvenance { trace_id: 777 };

    let err = decode_and_admit(&bytes, &codec, &table, expected, prov.clone()).unwrap_err();
    assert_eq!(rule_calls.load(Ordering::SeqCst), 1);
    assert_eq!(err.provenance(), &prov);
    assert!(!err.to_string().is_empty());
    let mismatch_err = err
        .source()
        .expect("Admission mismatch source")
        .downcast_ref::<Mismatch<NonDisplayProvenance>>()
        .expect("source is Mismatch<NonDisplayProvenance>");
    assert!(mismatch_err.to_string().contains("digest"));
    match &err {
        WireAdmissionFailure::Admission(mismatch) => {
            assert_eq!(mismatch_err, mismatch);
            assert_eq!(mismatch.provenance(), &prov);
            assert!(matches!(
                mismatch.status_at(Condition::Digest),
                Status::Mismatched
            ));
        }
        other => panic!("unexpected failure: {other:?}"),
    }
}
