use crate::certificate::{Certificate, Expected, ProjectionDigests, SourceRef};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Checked<S, Rev, C, Obs, R, E, P> {
    certificate: Certificate<S, Rev, C, Obs, R, E>,
    expected: Expected<S, Rev, C, Obs, R>,
    recomputed: ProjectionDigests,
    provenance: P,
}

impl<S, Rev, C, Obs, R, E, P> Checked<S, Rev, C, Obs, R, E, P> {
    pub(crate) fn new(
        certificate: Certificate<S, Rev, C, Obs, R, E>,
        expected: Expected<S, Rev, C, Obs, R>,
        recomputed: ProjectionDigests,
        provenance: P,
    ) -> Self {
        Self {
            certificate,
            expected,
            recomputed,
            provenance,
        }
    }

    pub fn certificate(&self) -> &Certificate<S, Rev, C, Obs, R, E> {
        &self.certificate
    }

    pub fn expected(&self) -> &Expected<S, Rev, C, Obs, R> {
        &self.expected
    }

    pub fn recomputed(&self) -> &ProjectionDigests {
        &self.recomputed
    }

    pub fn rule_revision(&self) -> &str {
        &self.certificate.rule_revision
    }

    pub fn source(&self) -> &SourceRef<S, Rev> {
        &self.certificate.source
    }

    pub fn provenance(&self) -> &P {
        &self.provenance
    }

    pub fn into_certificate(self) -> Certificate<S, Rev, C, Obs, R, E> {
        self.certificate
    }

    #[allow(clippy::type_complexity)]
    pub fn into_parts(
        self,
    ) -> (
        Certificate<S, Rev, C, Obs, R, E>,
        Expected<S, Rev, C, Obs, R>,
        ProjectionDigests,
        P,
    ) {
        (
            self.certificate,
            self.expected,
            self.recomputed,
            self.provenance,
        )
    }
}

#[cfg(doctest)]
#[doc = "```compile_fail,E0451\nuse neco_quotient_certificate::{\n    Certificate, Checked, Expected, ProjectionDigests, ResidualSet, SourceRef,\n};\nlet source = SourceRef { identity: String::from(\"src\"), revision: 1_u64 };\nlet certificate = Certificate {\n    rule_revision: String::from(\"rule@1\"),\n    source: source.clone(),\n    coordinate: 1_u32,\n    digests: ProjectionDigests::new(),\n    residuals: ResidualSet::<u8>::new([]),\n    observations: 1_u32,\n    evidence: 1_u32,\n};\nlet expected = Expected {\n    rule_revision: String::from(\"rule@1\"),\n    source,\n    coordinate: 1_u32,\n    observations: 1_u32,\n    residuals: ResidualSet::<u8>::new([]),\n};\nlet _forged: Checked<String, u64, u32, u32, u8, u32, &str> = Checked {\n    certificate,\n    expected,\n    recomputed: ProjectionDigests::new(),\n    provenance: \"caller\",\n};\n```"]
pub struct _CheckedOpaqueBoundaryDoctest;

#[cfg(doctest)]
#[doc = "```compile_fail,E0616\nuse neco_quotient_certificate::Checked;\nfn _read(checked: &Checked<String, u64, u32, u32, u8, u32, &str>) {\n    let _ = &checked.certificate;\n}\n```"]
pub struct _CheckedPrivateCertificateFieldDoctest;

#[cfg(doctest)]
#[doc = "```compile_fail,E0616\nuse neco_quotient_certificate::Checked;\nfn _read(checked: &Checked<String, u64, u32, u32, u8, u32, &str>) {\n    let _ = &checked.expected;\n}\n```"]
pub struct _CheckedPrivateExpectedFieldDoctest;

#[cfg(doctest)]
#[doc = "```compile_fail,E0616\nuse neco_quotient_certificate::Checked;\nfn _read(checked: &Checked<String, u64, u32, u32, u8, u32, &str>) {\n    let _ = &checked.recomputed;\n}\n```"]
pub struct _CheckedPrivateRecomputedFieldDoctest;

#[cfg(doctest)]
#[doc = "```compile_fail,E0616\nuse neco_quotient_certificate::Checked;\nfn _read(checked: &Checked<String, u64, u32, u32, u8, u32, &str>) {\n    let _ = &checked.provenance;\n}\n```"]
pub struct _CheckedPrivateProvenanceFieldDoctest;
