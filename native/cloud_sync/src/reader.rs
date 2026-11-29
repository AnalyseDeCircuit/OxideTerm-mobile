use std::collections::{BTreeMap, BTreeSet};

use argon2::{Algorithm, Argon2, Params, Version};
use chacha20poly1305::{
    ChaCha20Poly1305, KeyInit, Nonce,
    aead::{AeadInPlace, Tag},
};
use oxideterm_sync_core::{PublicationId, ReplicaSnapshot, SnapshotPayload, SyncReplica};
use serde::Serialize;
use serde_json::Value;
use sha2::{Digest, Sha256};
use uuid::Uuid;
use zeroize::Zeroizing;

pub const INVALID: i32 = 1;
const UNLOCK: i32 = 2;
const MEMORY: i32 = 3;
const VERSION: i32 = 4;
const MAX_BYTES: usize = 10 * 1024 * 1024;
const PREFIX: usize = 65;
const TAG: usize = 16;

#[derive(Serialize)]
pub struct Record {
    kind: String,
    id: String,
    conflict: bool,
    fields: BTreeMap<String, Value>,
}

pub struct Reader {
    password: Zeroizing<Vec<u8>>,
    last_key: Option<(u32, [u8; 32], Zeroizing<[u8; 32]>)>,
    writer: Uuid,
    replica: SyncReplica,
}

impl Reader {
    pub fn new(password: Zeroizing<Vec<u8>>) -> Self {
        Self::for_device(password, Uuid::nil())
    }

    pub fn for_device(password: Zeroizing<Vec<u8>>, writer: Uuid) -> Self {
        Self {
            password,
            last_key: None,
            writer,
            replica: SyncReplica::new(writer),
        }
    }

    fn key(&mut self, kdf: u32, salt: [u8; 32]) -> Result<&[u8; 32], i32> {
        if self
            .last_key
            .as_ref()
            .is_some_and(|(k, s, _)| *k == kdf && *s == salt)
        {
            return self
                .last_key
                .as_ref()
                .map(|(_, _, key)| &**key)
                .ok_or(INVALID);
        }
        let (memory, rounds) = match kdf {
            0 | 1 => (262_144, 4),
            2 => (524_288, 6),
            _ => return Err(VERSION),
        };
        let params = Params::new(memory, rounds, 4, Some(32)).map_err(|_| INVALID)?;
        // Fallible allocation avoids aborting a process that cannot afford the desktop KDF.
        let mut blocks = Vec::new();
        blocks
            .try_reserve_exact(params.block_count())
            .map_err(|_| MEMORY)?;
        blocks.resize(params.block_count(), argon2::Block::default());
        let mut blocks = Zeroizing::new(blocks);
        let mut key = Zeroizing::new([0; 32]);
        Argon2::new(Algorithm::Argon2id, Version::V0x13, params)
            .hash_password_into_with_memory(&self.password, &salt, &mut *key, &mut *blocks)
            .map_err(|_| INVALID)?;
        self.last_key = Some((kdf, salt, key));
        self.last_key
            .as_ref()
            .map(|(_, _, key)| &**key)
            .ok_or(INVALID)
    }

    pub fn add(&mut self, path: &str, bytes: &[u8]) -> Result<(), i32> {
        let snapshot = self.decode_snapshot(path, bytes)?;
        self.replica.merge(snapshot).map_err(|_| INVALID)
    }

    pub(crate) fn decode_snapshot(
        &mut self,
        path: &str,
        bytes: &[u8],
    ) -> Result<ReplicaSnapshot, i32> {
        if !(PREFIX + TAG + 1..=MAX_BYTES).contains(&bytes.len()) || &bytes[..5] != b"OXIDE" {
            return Err(INVALID);
        }
        let number = |offset| u32::from_le_bytes(bytes[offset..offset + 4].try_into().unwrap());
        if number(5) != 2 {
            return Err(VERSION);
        }
        let kdf = number(9);
        let end = bytes.len() - TAG;
        if number(13) != 0 || number(17) as usize != end - PREFIX {
            return Err(INVALID);
        }
        let id = PublicationId::parse(path).map_err(|_| INVALID)?;
        if id.digest != format!("{:x}", Sha256::digest(bytes)) {
            return Err(INVALID);
        }
        let key = self.key(kdf, bytes[21..53].try_into().map_err(|_| INVALID)?)?;
        let mut plain = Zeroizing::new(bytes[PREFIX..end].to_vec());
        ChaCha20Poly1305::new(key.into())
            .decrypt_in_place_detached(
                Nonce::from_slice(&bytes[53..PREFIX]),
                &bytes[..PREFIX],
                &mut plain,
                Tag::<ChaCha20Poly1305>::from_slice(&bytes[end..]),
            )
            .map_err(|_| UNLOCK)?;
        if plain[0] != 2 {
            return Err(INVALID);
        }
        let SnapshotPayload {
            schema,
            writer,
            sequence,
            snapshot,
            ..
        } = SnapshotPayload::<ReplicaSnapshot>::decode(&plain[1..]).map_err(|_| INVALID)?;
        if schema != 3 || snapshot.schema() != 3 {
            return Err(VERSION);
        }
        if id.writer != writer || id.sequence != sequence {
            return Err(INVALID);
        }
        Ok(snapshot)
    }

    pub fn replica_mut(&mut self) -> &mut SyncReplica {
        &mut self.replica
    }

    pub(crate) fn restore(
        password: Zeroizing<Vec<u8>>,
        writer: Uuid,
        snapshot: ReplicaSnapshot,
    ) -> Result<Self, i32> {
        let replica = SyncReplica::load(snapshot, writer).map_err(|_| INVALID)?;
        Ok(Self {
            password,
            last_key: None,
            writer,
            replica,
        })
    }

    /// Reserve the sequence and persist the returned ciphertext before uploading it.
    pub fn publication(
        &mut self,
        sequence: u64,
        created_at_ms: i64,
    ) -> Result<(String, Vec<u8>), i32> {
        if self.writer.is_nil() || sequence == 0 || self.password.len() < 6 {
            return Err(INVALID);
        }
        let payload = SnapshotPayload {
            schema: 3,
            writer: self.writer,
            sequence,
            created_at_ms,
            snapshot: self.replica.snapshot(),
        }
        .encode()
        .map_err(|_| INVALID)?;
        let length = payload.len().checked_add(1).ok_or(INVALID)?;
        if length > MAX_BYTES - PREFIX - TAG {
            return Err(INVALID);
        }
        let mut salt = [0; 32];
        let mut nonce = [0; 12];
        getrandom::getrandom(&mut salt).map_err(|_| INVALID)?;
        getrandom::getrandom(&mut nonce).map_err(|_| INVALID)?;
        let kdf = 1u32;
        let mut bytes = Vec::with_capacity(PREFIX + length + TAG);
        bytes.extend_from_slice(b"OXIDE");
        for n in [2u32, kdf, 0, length as u32] {
            bytes.extend_from_slice(&n.to_le_bytes());
        }
        bytes.extend_from_slice(&salt);
        bytes.extend_from_slice(&nonce);
        let mut body = Zeroizing::new(Vec::with_capacity(length));
        body.push(2);
        body.extend_from_slice(&payload);
        let tag = ChaCha20Poly1305::new(self.key(kdf, salt)?.into())
            .encrypt_in_place_detached(Nonce::from_slice(&nonce), &bytes, &mut body)
            .map_err(|_| INVALID)?;
        bytes.extend_from_slice(&body);
        bytes.extend_from_slice(&tag);
        let id = PublicationId {
            writer: self.writer,
            sequence,
            digest: format!("{:x}", Sha256::digest(&bytes)),
        };
        Ok((id.path(), bytes))
    }

    pub fn records(&self, kinds: &[String]) -> Result<Vec<Record>, i32> {
        let mut rows = BTreeMap::new();
        for field in self.replica.fields().map_err(|_| INVALID)? {
            if !kinds.contains(&field.resource.kind) {
                continue;
            }
            let values = self.replica.field_values(&field).map_err(|_| INVALID)?;
            rows.entry(field.resource)
                .or_insert_with(BTreeMap::new)
                .insert(field.group, values);
        }
        let mut records = Vec::new();
        for (resource, mut row) in rows {
            let presence = row.remove("$present").ok_or(INVALID)?;
            let present = presence
                .into_iter()
                .map(|v| v.ok_or(INVALID)?.decode::<bool>().map_err(|_| INVALID))
                .collect::<Result<BTreeSet<_>, _>>()?;
            if !present.contains(&true) {
                continue;
            }
            let conflict = present.len() > 1 || row.values().any(|values| values.len() > 1);
            let mut fields = BTreeMap::new();
            for (group, values) in row {
                if let [Some(value)] = values.as_slice() {
                    fields.insert(group, value.decode().map_err(|_| INVALID)?);
                }
            }
            records.push(Record {
                kind: resource.kind,
                id: resource.id,
                conflict,
                fields,
            });
        }
        Ok(records)
    }
}
