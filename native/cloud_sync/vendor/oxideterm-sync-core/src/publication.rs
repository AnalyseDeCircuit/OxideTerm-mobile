// Copyright (C) 2026 AnalyseDeCircuit

use anyhow::{Result, bail};
use serde::{Deserialize, Serialize, de::DeserializeOwned};
use uuid::Uuid;
use zeroize::Zeroizing;

#[derive(Clone, Debug, Eq, PartialEq, Ord, PartialOrd, Serialize, Deserialize)]
pub struct PublicationId {
    pub writer: Uuid,
    pub sequence: u64,
    pub digest: String,
}

impl PublicationId {
    pub fn path(&self) -> String {
        format!(
            "sync-v3/{}/{}-{}.oxide",
            self.writer, self.sequence, self.digest
        )
    }

    pub fn parse(path: &str) -> Result<Self> {
        let parts = path.split('/').collect::<Vec<_>>();
        if parts.len() != 3 || parts[0] != "sync-v3" {
            bail!("Invalid sync publication path");
        }
        let writer = Uuid::parse_str(parts[1])
            .map_err(|_| anyhow::anyhow!("Invalid sync writer identity"))?;
        let (sequence, digest) = parts[2]
            .strip_suffix(".oxide")
            .and_then(|name| name.split_once('-'))
            .ok_or_else(|| anyhow::anyhow!("Invalid sync publication filename"))?;
        let sequence = sequence
            .parse()
            .map_err(|_| anyhow::anyhow!("Invalid sync publication sequence"))?;
        if writer.is_nil()
            || sequence == 0
            || digest.len() != 64
            || !digest
                .bytes()
                .all(|byte| byte.is_ascii_digit() || (b'a'..=b'f').contains(&byte))
        {
            bail!("Invalid sync publication identity");
        }
        let id = Self {
            writer,
            sequence,
            digest: digest.into(),
        };
        if id.path() != path {
            bail!("Noncanonical sync publication path");
        }
        Ok(id)
    }
}

#[derive(Serialize, Deserialize)]
pub struct SnapshotPayload<S> {
    pub schema: u32,
    pub writer: Uuid,
    pub sequence: u64,
    pub created_at_ms: i64,
    pub snapshot: S,
}

impl<S: Serialize> SnapshotPayload<S> {
    pub fn encode(&self) -> Result<Zeroizing<Vec<u8>>> {
        if self.schema != 3 || self.writer.is_nil() || self.sequence == 0 {
            bail!("Invalid sync publication identity");
        }
        rmp_serde::to_vec_named(self)
            .map(Zeroizing::new)
            .map_err(|_| anyhow::anyhow!("Cannot encode cloud sync snapshot"))
    }
}

impl<S: DeserializeOwned> SnapshotPayload<S> {
    pub fn decode(bytes: &[u8]) -> Result<Self> {
        rmp_serde::from_slice(bytes).map_err(|_| anyhow::anyhow!("Invalid cloud sync snapshot"))
    }
}
