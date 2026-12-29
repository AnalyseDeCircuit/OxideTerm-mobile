//! One encrypted checkpoint per sync space. The caller supplies that space's
//! device-only key from secure storage, independently of the cloud password.
use std::{
    fs::{self, File, OpenOptions},
    io::{ErrorKind, Write},
    path::{Path, PathBuf},
};

use anyhow::{Context, Result, bail};
use chacha20poly1305::{KeyInit, XChaCha20Poly1305, XNonce, aead::AeadInPlace};
use oxideterm_sync_core::{PublicationId, ReplicaSnapshot, SyncValues, content_digest};
use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroizing;

use crate::Reader;

const DOMAIN: &[u8] = b"OxideTerm mobile replica checkpoint v1";

#[derive(Serialize, Deserialize)]
struct State {
    writer: Uuid,
    sequence: u64,
    replica: ReplicaSnapshot,
    effective: SyncValues,
    pending: Option<(String, Vec<u8>)>,
    #[serde(default)]
    pending_passwords: bool,
    #[serde(default)]
    acknowledged: Vec<(String, u64)>,
    #[serde(default)]
    cloud_anchor: Option<String>,
}

pub struct ReplicaStore {
    directory: PathBuf,
    _lock: File,
    key: Zeroizing<[u8; 32]>,
    state: State,
    reader: Reader,
    reopen_required: bool,
    preparing: Option<Uuid>,
}

impl ReplicaStore {
    pub fn open(
        directory: &Path,
        key: Zeroizing<[u8; 32]>,
        password: Zeroizing<Vec<u8>>,
    ) -> Result<Self> {
        Self::open_after_apply(directory, key, password, None)
    }
    pub fn open_after_apply(
        directory: &Path,
        key: Zeroizing<[u8; 32]>,
        password: Zeroizing<Vec<u8>>,
        receipt: Option<Uuid>,
    ) -> Result<Self> {
        fs::create_dir_all(directory)?;
        let lock = OpenOptions::new()
            .create(true)
            .truncate(false)
            .write(true)
            .open(directory.join("lock"))?;
        // std's Unix file-lock implementation excludes Android, despite bionic
        // providing flock. Keep the same nonblocking, descriptor-owned lock.
        #[cfg(target_os = "android")]
        {
            use std::os::fd::AsRawFd;
            if unsafe { libc::flock(lock.as_raw_fd(), libc::LOCK_EX | libc::LOCK_NB) } != 0 {
                return Err(std::io::Error::last_os_error()).context("Cannot lock sync space");
            }
        }
        #[cfg(not(target_os = "android"))]
        lock.try_lock().context("Sync space is already in use")?;
        let confirmed = receipt.map(|id| directory.join(format!("prepared-{id}")));
        let recover = match &confirmed {
            Some(p) => p.try_exists()?,
            None => false,
        };
        let checkpoint = directory.join("checkpoint");
        let path = if recover {
            confirmed.as_ref().unwrap()
        } else {
            &checkpoint
        };
        let (state, reader, new) = match fs::read(path) {
            Ok(bytes) => {
                if bytes.len() < 24 + 16 {
                    bail!("Invalid sync checkpoint");
                }
                let mut payload = Zeroizing::new(bytes[24..].to_vec());
                XChaCha20Poly1305::new((&*key).into())
                    .decrypt_in_place(XNonce::from_slice(&bytes[..24]), DOMAIN, &mut *payload)
                    .map_err(|_| anyhow::anyhow!("Cannot unlock sync checkpoint"))?;
                let state: State = rmp_serde::from_slice(&payload)
                    .map_err(|_| anyhow::anyhow!("Invalid sync checkpoint"))?;
                if state.writer.is_nil() {
                    bail!("Invalid checkpoint writer");
                }
                if let Some((path, bytes)) = &state.pending {
                    let id = PublicationId::parse(path)?;
                    if id.writer != state.writer
                        || id.sequence != state.sequence
                        || id.digest != content_digest(bytes)
                    {
                        bail!("Invalid pending publication");
                    }
                }
                let reader = Reader::restore(password, state.writer, state.replica.clone())
                    .map_err(|_| anyhow::anyhow!("Invalid local replica"))?;
                (state, reader, false)
            }
            Err(e) if e.kind() == ErrorKind::NotFound => {
                let writer = Uuid::new_v4();
                let mut reader = Reader::for_device(password, writer);
                let state = State {
                    writer,
                    sequence: 0,
                    replica: reader.replica_mut().snapshot(),
                    effective: SyncValues::new(),
                    pending: None,
                    pending_passwords: false,
                    acknowledged: vec![],
                    cloud_anchor: None,
                };
                (state, reader, true)
            }
            Err(e) => return Err(e.into()),
        };
        if recover {
            fs::rename(path, &checkpoint)?;
            sync_directory(directory)?;
        }
        for f in fs::read_dir(directory)? {
            let f = f?;
            if f.file_name()
                .to_str()
                .and_then(|n| n.strip_prefix("prepared-"))
                .and_then(|n| Uuid::parse_str(n).ok())
                .is_some()
            {
                fs::remove_file(f.path())?;
            }
        }
        let mut store = Self {
            preparing: None,
            directory: directory.into(),
            _lock: lock,
            key,
            state,
            reader,
            reopen_required: false,
        };
        if new {
            store.persist()?;
        }
        Ok(store)
    }

    pub fn pending(&self) -> Option<(&str, &[u8])> {
        if self.reopen_required || self.preparing.is_some() {
            return None;
        }
        self.state
            .pending
            .as_ref()
            .map(|(path, bytes)| (path.as_str(), bytes.as_slice()))
    }

    pub(crate) fn has_password_changes(&self) -> bool {
        self.state.pending_passwords
    }

    pub(crate) fn stage_passwords(
        &mut self,
        passwords: std::collections::BTreeMap<String, String>,
    ) -> Result<()> {
        let changed = crate::passwords::write(self.edit()?.replica_mut(), passwords)?;
        self.state.pending_passwords = changed;
        Ok(())
    }

    pub(crate) fn verify_space(
        &mut self,
        remote: &mut oxideterm_sync_core::SyncReplica,
    ) -> Result<()> {
        if let Some(anchor) = &self.state.cloud_anchor {
            if !remote.contains_change(anchor) {
                bail!("The destination no longer contains the confirmed sync history");
            }
        } else {
            self.state.cloud_anchor = remote.history_anchor();
        }
        Ok(())
    }
    pub(crate) fn read_remote(&mut self, path: &str, bytes: &[u8]) -> Result<ReplicaSnapshot, i32> {
        self.reader.decode_snapshot(path, bytes)
    }
    pub fn writer(&self) -> Uuid {
        self.state.writer
    }

    pub fn effective(&self) -> &SyncValues {
        &self.state.effective
    }

    pub fn edit(&mut self) -> Result<&mut Reader> {
        if self.reopen_required || self.preparing.is_some() || self.state.pending.is_some() {
            bail!("Finish pending synchronization before editing the replica");
        }
        Ok(&mut self.reader)
    }

    /// Called with the values actually applied locally. A pending publication
    /// becomes available to the transport only after this checkpoint succeeds.
    pub fn checkpoint(&mut self, effective: SyncValues, publish_at_ms: Option<i64>) -> Result<()> {
        self.save_checkpoint(effective, publish_at_ms, None)
    }
    pub fn save_checkpoint(
        &mut self,
        effective: SyncValues,
        publish_at_ms: Option<i64>,
        transaction: Option<Uuid>,
    ) -> Result<()> {
        self.edit()?;
        if let Some(now) = publish_at_ms {
            let next = self
                .state
                .sequence
                .checked_add(1)
                .context("Publication sequence exhausted")?;
            let pending = self
                .reader
                .publication(next, now)
                .map_err(|_| anyhow::anyhow!("Cannot prepare publication"))?;
            self.state.pending = Some(pending);
            self.state.sequence = next;
        }
        self.state.replica = self.reader.replica_mut().snapshot();
        self.state.effective = effective;
        self.preparing = transaction;
        self.persist()
    }

    pub fn acknowledge(&mut self, verified_path: &str) -> Result<()> {
        if self.reopen_required || self.pending().map(|p| p.0) != Some(verified_path) {
            bail!("Acknowledgement does not match the pending publication");
        }
        self.state
            .acknowledged
            .push((verified_path.into(), unix_seconds()?));
        if self.state.cloud_anchor.is_none() {
            self.state.cloud_anchor = self.reader.replica_mut().history_anchor();
        }
        self.state.pending = None;
        self.state.pending_passwords = false;
        self.persist()
    }

    pub fn obsolete(&self) -> Result<Vec<String>> {
        Ok(superseded(
            &self.state.acknowledged,
            self.state.writer,
            unix_seconds()?,
        ))
    }
    pub fn forget(&mut self, path: &str) -> Result<()> {
        if !self.obsolete()?.iter().any(|p| p == path) {
            bail!("Publication is retained");
        }
        self.state.acknowledged.retain(|(p, _)| p != path);
        self.persist()
    }
    fn persist(&mut self) -> Result<()> {
        self.reopen_required = true;
        let mut bytes = Zeroizing::new(
            rmp_serde::to_vec_named(&self.state)
                .map_err(|_| anyhow::anyhow!("Cannot encode sync checkpoint"))?,
        );
        let mut nonce = [0; 24];
        getrandom::getrandom(&mut nonce)
            .map_err(|_| anyhow::anyhow!("Cannot create checkpoint nonce"))?;
        XChaCha20Poly1305::new((&*self.key).into())
            .encrypt_in_place(XNonce::from_slice(&nonce), DOMAIN, &mut *bytes)
            .map_err(|_| anyhow::anyhow!("Cannot encrypt sync checkpoint"))?;
        let temp = self.directory.join("checkpoint.new");
        let mut file = File::create(&temp)?;
        file.write_all(&nonce)?;
        file.write_all(&bytes)?;
        file.sync_all()?;
        drop(file);
        let name = self
            .preparing
            .map(|id| format!("prepared-{id}"))
            .unwrap_or_else(|| "checkpoint".into());
        fs::rename(temp, self.directory.join(name))?;
        sync_directory(&self.directory)?;
        self.reopen_required = false;
        Ok(())
    }
}

// Windows cannot open a directory as a file, so the rename is durable only
// after a supported flush; Unix and Android fsync the directory entry instead.
#[cfg(unix)]
fn sync_directory(directory: &Path) -> Result<()> {
    File::open(directory)?.sync_all()?;
    Ok(())
}
#[cfg(not(unix))]
fn sync_directory(_directory: &Path) -> Result<()> {
    Ok(())
}

fn unix_seconds() -> Result<u64> {
    Ok(std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)?
        .as_secs())
}

fn superseded(history: &[(String, u64)], writer: Uuid, now: u64) -> Vec<String> {
    history
        .iter()
        .take(history.len().saturating_sub(5))
        .filter(|(p, t)| {
            now.saturating_sub(*t) > 86400
                && PublicationId::parse(p).is_ok_and(|id| id.writer == writer)
        })
        .map(|(p, _)| p.clone())
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cleanup_retains_recent_acknowledgements_latest_five_and_other_devices() {
        let writer = Uuid::from_u128(1);
        let other = Uuid::from_u128(2);
        let path = |writer, sequence| {
            PublicationId {
                writer,
                sequence,
                digest: "a".repeat(64),
            }
            .path()
        };
        let now = 200000;
        let history = [
            (path(writer, 1), 1),
            (path(other, 2), 1),
            (path(writer, 3), now - 86400),
            (path(writer, 4), 1),
            (path(writer, 5), 1),
            (path(writer, 6), 1),
            (path(writer, 7), 1),
            (path(writer, 8), 1),
        ];
        assert_eq!(superseded(&history, writer, now), [path(writer, 1)]);
    }
}
