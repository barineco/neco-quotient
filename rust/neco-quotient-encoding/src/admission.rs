use alloc::vec::Vec;
use core::fmt::{self, Debug, Display};

use neco_json::JsonValue;
use neco_quotient_certificate::{
    admit, Certificate, Checked, Expected, Mismatch, ResidualSet, RuleTable, SourceRef,
};

use crate::canonical::decode_canonical;
use crate::certificate::{CertificateWire, SourceRefWire};
use crate::failure::EncodingFailure;

const DECODE_CERTIFICATE: &str = "decode_certificate";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum WireCertificateField {
    Source,
    Coordinate,
    Observations,
    Residual { index: usize },
    Evidence,
}

impl fmt::Display for WireCertificateField {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Source => formatter.write_str("source"),
            Self::Coordinate => formatter.write_str("coordinate"),
            Self::Observations => formatter.write_str("observations"),
            Self::Residual { index } => write!(formatter, "residuals[{index}]"),
            Self::Evidence => formatter.write_str("evidence"),
        }
    }
}

pub trait WireCertificateCodec {
    type SourceIdentity;
    type SourceRevision;
    type Coordinate;
    type Observations;
    type Residual: Eq;
    type Evidence;
    type Error;

    fn decode_source(
        &self,
        wire: &SourceRefWire,
    ) -> Result<SourceRef<Self::SourceIdentity, Self::SourceRevision>, Self::Error>;

    fn decode_coordinate(&self, value: &JsonValue) -> Result<Self::Coordinate, Self::Error>;

    fn decode_observations(&self, value: &JsonValue) -> Result<Self::Observations, Self::Error>;

    fn decode_residual(&self, value: &JsonValue) -> Result<Self::Residual, Self::Error>;

    fn decode_evidence(&self, value: &JsonValue) -> Result<Self::Evidence, Self::Error>;
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum WireDecodeFailure<E> {
    Encoding(EncodingFailure),
    Codec {
        operation: &'static str,
        field: WireCertificateField,
        source: E,
    },
}

impl<E: fmt::Display> fmt::Display for WireDecodeFailure<E> {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Encoding(failure) => write!(formatter, "{DECODE_CERTIFICATE}: {failure}"),
            Self::Codec {
                operation,
                field,
                source,
            } => write!(formatter, "{operation}: field {field}: {source}"),
        }
    }
}

impl<E: core::error::Error + 'static> core::error::Error for WireDecodeFailure<E> {
    fn source(&self) -> Option<&(dyn core::error::Error + 'static)> {
        match self {
            Self::Encoding(failure) => Some(failure),
            Self::Codec { source, .. } => Some(source),
        }
    }
}

#[allow(clippy::large_enum_variant)]
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum WireAdmissionFailure<E, P> {
    Decode {
        failure: WireDecodeFailure<E>,
        provenance: P,
    },
    Admission(Mismatch<P>),
}

impl<E, P> WireAdmissionFailure<E, P> {
    pub fn provenance(&self) -> &P {
        match self {
            Self::Decode { provenance, .. } => provenance,
            Self::Admission(mismatch) => mismatch.provenance(),
        }
    }
}

impl<E: fmt::Display, P> fmt::Display for WireAdmissionFailure<E, P> {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Decode { failure, .. } => write!(formatter, "decode_and_admit: {failure}"),
            Self::Admission(mismatch) => write!(formatter, "decode_and_admit: {mismatch}"),
        }
    }
}

impl<E: core::error::Error + 'static, P: fmt::Debug + 'static> core::error::Error
    for WireAdmissionFailure<E, P>
{
    fn source(&self) -> Option<&(dyn core::error::Error + 'static)> {
        match self {
            Self::Decode { failure, .. } => Some(failure),
            Self::Admission(mismatch) => Some(mismatch),
        }
    }
}

#[allow(clippy::type_complexity)]
pub fn decode_certificate<C: WireCertificateCodec>(
    bytes: &[u8],
    codec: &C,
) -> Result<
    Certificate<
        C::SourceIdentity,
        C::SourceRevision,
        C::Coordinate,
        C::Observations,
        C::Residual,
        C::Evidence,
    >,
    WireDecodeFailure<C::Error>,
> {
    let value = decode_canonical(bytes).map_err(WireDecodeFailure::Encoding)?;
    let wire = CertificateWire::from_value(&value).map_err(WireDecodeFailure::Encoding)?;
    let source = codec
        .decode_source(&wire.source)
        .map_err(|source| WireDecodeFailure::Codec {
            operation: DECODE_CERTIFICATE,
            field: WireCertificateField::Source,
            source,
        })?;
    let coordinate = codec
        .decode_coordinate(&wire.coordinate)
        .map_err(|source| WireDecodeFailure::Codec {
            operation: DECODE_CERTIFICATE,
            field: WireCertificateField::Coordinate,
            source,
        })?;
    let observations = codec
        .decode_observations(&wire.observations)
        .map_err(|source| WireDecodeFailure::Codec {
            operation: DECODE_CERTIFICATE,
            field: WireCertificateField::Observations,
            source,
        })?;
    let mut residuals = Vec::with_capacity(wire.residuals.len());
    for (index, item) in wire.residuals.iter().enumerate() {
        let residual = codec
            .decode_residual(item)
            .map_err(|source| WireDecodeFailure::Codec {
                operation: DECODE_CERTIFICATE,
                field: WireCertificateField::Residual { index },
                source,
            })?;
        residuals.push(residual);
    }
    let evidence =
        codec
            .decode_evidence(&wire.evidence)
            .map_err(|source| WireDecodeFailure::Codec {
                operation: DECODE_CERTIFICATE,
                field: WireCertificateField::Evidence,
                source,
            })?;
    Ok(Certificate {
        rule_revision: wire.rule_revision,
        source,
        coordinate,
        digests: wire.digests,
        residuals: ResidualSet::new(residuals),
        observations,
        evidence,
    })
}

#[allow(clippy::result_large_err, clippy::type_complexity)]
pub fn decode_and_admit<C, P>(
    bytes: &[u8],
    codec: &C,
    table: &RuleTable<
        C::SourceIdentity,
        C::SourceRevision,
        C::Coordinate,
        C::Observations,
        C::Evidence,
    >,
    expected: Expected<
        C::SourceIdentity,
        C::SourceRevision,
        C::Coordinate,
        C::Observations,
        C::Residual,
    >,
    provenance: P,
) -> Result<
    Checked<
        C::SourceIdentity,
        C::SourceRevision,
        C::Coordinate,
        C::Observations,
        C::Residual,
        C::Evidence,
        P,
    >,
    WireAdmissionFailure<C::Error, P>,
>
where
    C: WireCertificateCodec,
    C::SourceIdentity: Eq + Display,
    C::SourceRevision: Eq + Display,
    C::Coordinate: Eq + Debug,
    C::Observations: Eq + Debug,
    C::Residual: Eq + Debug,
    P: Clone,
{
    let certificate = match decode_certificate(bytes, codec) {
        Ok(certificate) => certificate,
        Err(failure) => {
            return Err(WireAdmissionFailure::Decode {
                failure,
                provenance,
            })
        }
    };
    admit(table, certificate, expected, provenance).map_err(WireAdmissionFailure::Admission)
}
