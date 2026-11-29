// Copyright (C) 2026 AnalyseDeCircuit

//! OxideTerm v3 causal replicas and the plaintext publication wire format.
//! Callers own authenticated encryption, storage and application of local changes.

mod model;
mod publication;
mod replica;

pub use model::{
    FieldValue, ResourceKind, SyncCandidate, SyncConflict, SyncField, SyncResource, SyncValues,
    clear_json, content_digest,
};
pub use publication::{PublicationId, SnapshotPayload};
pub use replica::{ReplicaSnapshot, SyncReplica};
