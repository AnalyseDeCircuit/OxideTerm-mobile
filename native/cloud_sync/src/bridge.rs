use crate::{
    ReplicaStore, input,
    session::{
        LocalBle, LocalForward, LocalHost, LocalMosh, LocalQuickCommand, LocalTelnet, Session,
    },
};
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    collections::{BTreeMap, BTreeSet},
    panic::{AssertUnwindSafe, catch_unwind},
    path::Path,
    ptr,
};
use zeroize::Zeroizing;

#[unsafe(no_mangle)]
extern "C" fn oxide_replica_open(
    dir: *const u8,
    n: usize,
    key: *const u8,
    password: *const u8,
    p: usize,
    receipt: *const u8,
    receipt_len: usize,
) -> *mut Session {
    catch_unwind(AssertUnwindSafe(|| {
        let dir = std::str::from_utf8(input(dir, n)).ok()?;
        let receipt = match std::str::from_utf8(input(receipt, receipt_len)).ok()? {
            "" => None,
            value => Some(uuid::Uuid::parse_str(value).ok()?),
        };
        let store = ReplicaStore::open_after_apply(
            Path::new(dir),
            Zeroizing::new(input(key, 32).try_into().ok()?),
            Zeroizing::new(input(password, p).to_vec()),
            receipt,
        )
        .ok()?;
        Some(Box::into_raw(Box::new(Session::new(store))))
    }))
    .ok()
    .flatten()
    .unwrap_or(ptr::null_mut())
}
#[unsafe(no_mangle)]
extern "C" fn oxide_replica_close(s: *mut Session) {
    drop(unsafe { Box::from_raw(s) });
}
#[unsafe(no_mangle)]
extern "C" fn oxide_replica_merge(
    s: *mut Session,
    path: *const u8,
    n: usize,
    body: *const u8,
    len: usize,
) -> i32 {
    catch_unwind(AssertUnwindSafe(|| {
        let path = std::str::from_utf8(input(path, n)).map_err(|_| 1)?;
        unsafe { &mut *s }.merge(path, input(body, len))
    }))
    .unwrap_or(Err(1))
    .err()
    .unwrap_or(0)
}
#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case", deny_unknown_fields)]
enum Command {
    Capture {
        hosts: Vec<LocalHost>,
        #[serde(default)]
        forwards: Vec<LocalForward>,
        #[serde(default)]
        commands: Vec<LocalQuickCommand>,
        #[serde(default)]
        telnets: Vec<LocalTelnet>,
        #[serde(default)]
        moshes: Vec<LocalMosh>,
        #[serde(default)]
        bles: Vec<LocalBle>,
        created: String,
        #[serde(default)]
        created_ms: u64,
    },
    Preview,
    Passwords {
        keys: Vec<String>,
    },
    PendingPasswords,
    VerifySpace,
    Resolve {
        token: String,
        operation: String,
    },
    Commit {
        #[serde(default)]
        passwords: BTreeMap<String, String>,
        applied: BTreeSet<String>,
        #[serde(default)]
        applied_forwards: BTreeSet<String>,
        #[serde(default)]
        applied_commands: BTreeSet<String>,
        #[serde(default)]
        applied_telnets: BTreeSet<String>,
        #[serde(default)]
        applied_moshes: BTreeSet<String>,
        #[serde(default)]
        applied_bles: BTreeSet<String>,
        #[serde(default)]
        excluded_bles: BTreeSet<String>,
        now: i64,
        transaction: uuid::Uuid,
    },
    Pending,
    Obsolete,
    Forget {
        path: String,
    },
    Ack {
        path: String,
    },
}
#[unsafe(no_mangle)]
extern "C" fn oxide_replica_command(
    s: *mut Session,
    request: *const u8,
    n: usize,
    len: *mut usize,
) -> *mut u8 {
    let result = catch_unwind(AssertUnwindSafe(|| -> anyhow::Result<Vec<u8>> {
        let s = unsafe { &mut *s };
        let mut value = match serde_json::from_slice(input(request, n))? {
            Command::Capture {
                hosts,
                forwards,
                commands,
                telnets,
                moshes,
                bles,
                created,
                created_ms,
            } => s.capture(
                hosts, forwards, commands, telnets, moshes, bles, &created, created_ms,
            )?,
            Command::VerifySpace => {
                s.verify_space()?;
                Value::Null
            }
            Command::Preview => s.preview()?,
            Command::Passwords { keys } => {
                crate::passwords::read(s.store.edit()?.replica_mut(), &keys)
            }
            Command::PendingPasswords => {
                json!(s.store.pending().is_some() && s.store.has_password_changes())
            }
            Command::Resolve { token, operation } => {
                s.resolve(&token, &operation)?;
                Value::Null
            }
            Command::Commit {
                passwords,
                applied,
                applied_forwards,
                applied_commands,
                applied_telnets,
                applied_moshes,
                applied_bles,
                excluded_bles,
                now,
                transaction,
            } => {
                if !passwords.is_empty() {
                    s.stage_passwords(passwords)?;
                }
                s.commit(
                    applied,
                    applied_forwards,
                    applied_commands,
                    applied_telnets,
                    applied_moshes,
                    applied_bles,
                    excluded_bles,
                    now,
                    transaction,
                )?;
                Value::Null
            }
            Command::Obsolete => json!(s.store.obsolete()?),
            Command::Forget { path } => {
                s.store.forget(&path)?;
                Value::Null
            }
            Command::Pending => json!(s.store.pending().map(|p| p.0)),
            Command::Ack { path } => {
                s.store.acknowledge(&path)?;
                Value::Null
            }
        };
        let result = serde_json::to_vec(&value);
        oxideterm_sync_core::clear_json(&mut value);
        Ok(result?)
    }));
    let Ok(Ok(bytes)) = result else {
        return ptr::null_mut();
    };
    output(bytes, len)
}
fn output(bytes: Vec<u8>, len: *mut usize) -> *mut u8 {
    let buf = bytes.into_boxed_slice();
    unsafe { *len = buf.len() };
    Box::into_raw(buf).cast()
}
#[unsafe(no_mangle)]
extern "C" fn oxide_replica_pending(s: *mut Session, len: *mut usize) -> *mut u8 {
    catch_unwind(AssertUnwindSafe(|| {
        unsafe { &*s }
            .store
            .pending()
            .map(|(_, b)| output(b.to_vec(), len))
    }))
    .ok()
    .flatten()
    .unwrap_or(ptr::null_mut())
}
