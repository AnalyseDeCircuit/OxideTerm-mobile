mod bridge;
mod passwords;
mod reader;
mod session;
mod state;

pub use oxideterm_sync_core::{FieldValue, SyncField, SyncResource, SyncValues};
pub use reader::Reader;
pub use state::ReplicaStore;

use std::{ffi::c_char, io::Write, slice};
use zeroize::{Zeroize, Zeroizing};

fn input(p: *const u8, len: usize) -> &'static [u8] {
    // All input spans belong to the calling isolate for the duration of the call.
    unsafe { slice::from_raw_parts(p, len) }
}

#[unsafe(no_mangle)]
extern "C" fn oxide_sync_open(password: *const u8, len: usize) -> *mut Reader {
    Box::into_raw(Box::new(Reader::new(Zeroizing::new(
        input(password, len).to_vec(),
    ))))
}

#[unsafe(no_mangle)]
extern "C" fn oxide_sync_add(
    reader: *mut Reader,
    path: *const u8,
    path_len: usize,
    bytes: *const u8,
    bytes_len: usize,
) -> i32 {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let reader = unsafe { &mut *reader };
        let path = std::str::from_utf8(input(path, path_len)).map_err(|_| reader::INVALID)?;
        reader.add(path, input(bytes, bytes_len))
    }))
    .unwrap_or(Err(reader::INVALID))
    .err()
    .unwrap_or(0)
}

#[unsafe(no_mangle)]
extern "C" fn oxide_sync_records(
    reader: *mut Reader,
    kinds: *const u8,
    kinds_len: usize,
    out_len: *mut usize,
) -> *mut c_char {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let reader = unsafe { &mut *reader };
        #[derive(serde::Deserialize)]
        #[serde(untagged)]
        enum Request {
            Records(Vec<String>),
            Passwords { passwords: Vec<String> },
        }
        let request = serde_json::from_slice(input(kinds, kinds_len)).ok()?;
        let mut out = Zeroizing::new(Vec::new());
        match request {
            Request::Records(kinds) => {
                serde_json::to_writer(&mut *out, &reader.records(&kinds).ok()?).ok()?;
            }
            Request::Passwords { passwords } => {
                let mut values = passwords::read(reader.replica_mut(), &passwords);
                let result = serde_json::to_writer(&mut *out, &values);
                oxideterm_sync_core::clear_json(&mut values);
                result.ok()?;
            }
        }
        out.flush().ok()?;
        Some(out)
    }));
    let Ok(Some(mut out)) = result else {
        return std::ptr::null_mut();
    };
    let boxed = std::mem::take(&mut *out).into_boxed_slice();
    unsafe { *out_len = boxed.len() };
    Box::into_raw(boxed).cast()
}

#[unsafe(no_mangle)]
extern "C" fn oxide_sync_free_records(ptr: *mut u8, len: usize) {
    let mut bytes = unsafe { Box::from_raw(std::ptr::slice_from_raw_parts_mut(ptr, len)) };
    bytes.zeroize();
}

#[unsafe(no_mangle)]
extern "C" fn oxide_sync_close(reader: *mut Reader) {
    drop(unsafe { Box::from_raw(reader) });
}
