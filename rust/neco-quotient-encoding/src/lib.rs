#![no_std]

extern crate alloc;

pub mod admission;
pub mod canonical;
pub mod certificate;
pub mod digest;
pub mod failure;

pub use admission::{
    decode_and_admit, decode_certificate, WireAdmissionFailure, WireCertificateCodec,
    WireCertificateField, WireDecodeFailure,
};
pub use canonical::{canonical_bytes, decode_canonical};
pub use certificate::{
    normalize_residuals, CertificateWire, DigestScope, ProjectionDigestWire, SourceRefWire,
};
pub use digest::sha256_hex;
pub use failure::{EncodingCondition, EncodingFailure};
pub use neco_json::JsonValue;
