use std::collections::{BTreeMap, BTreeSet};

use argon2::{Algorithm, Argon2, Params, Version};
use automerge::{Automerge, ROOT, ReadDoc, Value as RegisterValue};
use chacha20poly1305::{
    ChaCha20Poly1305, KeyInit, Nonce,
    aead::{AeadInPlace, Tag},
};
use serde::{Deserialize, Serialize};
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

#[derive(Deserialize)]
struct Publication {
    schema: u32,
    writer: Uuid,
    sequence: u64,
    snapshot: Replica,
}

#[derive(Deserialize)]
struct Replica {
    schema: u32,
    document: Vec<u8>,
    values: BTreeMap<String, FieldBytes>,
}

#[derive(Deserialize)]
struct FieldBytes(#[serde(with = "serde_byte_list")] Zeroizing<Vec<u8>>);

mod serde_byte_list {
    use serde::{Deserialize, Deserializer};
    use zeroize::Zeroizing;

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Zeroizing<Vec<u8>>, D::Error> {
        Vec::<u8>::deserialize(d).map(Zeroizing::new)
    }
}

#[derive(Deserialize, Ord, PartialOrd, Eq, PartialEq)]
struct Identity {
    kind: String,
    id: String,
}

#[derive(Deserialize)]
struct Field {
    resource: Identity,
    group: String,
}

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
    document: Option<Automerge>,
    values: BTreeMap<String, FieldBytes>,
}

impl Reader {
    pub fn new(password: Zeroizing<Vec<u8>>) -> Self {
        Self {
            password,
            last_key: None,
            document: None,
            values: BTreeMap::new(),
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
        if path
            .rsplit_once('-')
            .map(|(_, digest)| digest.strip_suffix(".oxide"))
            != Some(Some(&format!("{:x}", Sha256::digest(bytes))))
        {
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
        let Publication {
            schema,
            writer,
            sequence,
            snapshot,
        } = rmp_serde::from_slice(&plain[1..]).map_err(|_| INVALID)?;
        if schema != 3 || snapshot.schema != 3 {
            return Err(VERSION);
        }
        let expected = format!("sync-v3/{writer}/{sequence}-");
        if writer.is_nil() || sequence == 0 || !path.starts_with(&expected) {
            return Err(INVALID);
        }
        let mut document = Automerge::load(&snapshot.document).map_err(|_| INVALID)?;
        for (hash, field) in &snapshot.values {
            if *hash != format!("{:x}", Sha256::digest(&*field.0)) {
                return Err(INVALID);
            }
        }
        // Validate each publication in isolation before allowing it into the merge.
        scan(&document, &snapshot.values, None)?;
        if let Some(current) = &mut self.document {
            current.merge(&mut document).map_err(|_| INVALID)?;
        } else {
            self.document = Some(document);
        }
        self.values.extend(snapshot.values);
        Ok(())
    }

    pub fn records(&self, kinds: &[String]) -> Result<Vec<Record>, i32> {
        let Some(document) = &self.document else {
            return Ok(vec![]);
        };
        scan(document, &self.values, Some(kinds))
    }
}

fn scan(
    doc: &Automerge,
    values: &BTreeMap<String, FieldBytes>,
    kinds: Option<&[String]>,
) -> Result<Vec<Record>, i32> {
    let mut rows: BTreeMap<Identity, BTreeMap<String, BTreeSet<Option<&str>>>> = BTreeMap::new();
    for key in doc.keys(ROOT) {
        let Field { resource, group } = serde_json::from_str(&key).map_err(|_| INVALID)?;
        if resource.id.is_empty() || resource.kind.is_empty() || group.is_empty() {
            return Err(INVALID);
        }
        if kinds.is_some_and(|kinds| !kinds.contains(&resource.kind)) {
            continue;
        }
        let cell = rows.entry(resource).or_default().entry(group).or_default();
        for (value, _) in doc.get_all(ROOT, &key).map_err(|_| INVALID)? {
            if let Some(reference) = value.as_str() {
                let (digest, id) = reference.split_once(':').ok_or(INVALID)?;
                Uuid::parse_str(id).map_err(|_| INVALID)?;
                if !values.contains_key(digest) {
                    return Err(INVALID);
                }
                cell.insert(Some(
                    values.get_key_value(digest).ok_or(INVALID)?.0.as_str(),
                ));
            } else if matches!(value, RegisterValue::Scalar(ref v) if v.is_null()) {
                cell.insert(None);
            } else {
                return Err(INVALID);
            }
        }
    }
    let mut records = Vec::new();
    for (Identity { kind, id }, mut row) in rows {
        let presence = row.remove("$present").ok_or(INVALID)?;
        if presence.is_empty() {
            return Err(INVALID);
        }
        let present = presence
            .iter()
            .map(|x| {
                let bytes = &values.get(x.ok_or(INVALID)?).ok_or(INVALID)?.0;
                serde_json::from_slice::<bool>(bytes).map_err(|_| INVALID)
            })
            .collect::<Result<BTreeSet<_>, _>>()?;
        if kinds.is_none() || !present.contains(&true) {
            continue;
        }
        let conflict = present.len() > 1 || row.values().any(|cell| cell.len() > 1);
        let mut fields = BTreeMap::new();
        for (group, cell) in row {
            if cell.len() == 1
                && let Some(Some(digest)) = cell.first()
            {
                fields.insert(
                    group,
                    serde_json::from_slice(&values[*digest].0).map_err(|_| INVALID)?,
                );
            }
        }
        records.push(Record {
            kind,
            id,
            conflict,
            fields,
        });
    }
    Ok(records)
}
