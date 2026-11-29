use regex::{Match, Regex, RegexBuilder};
use std::{
    collections::VecDeque,
    slice, str,
    sync::{Arc, LazyLock, Mutex},
};

const MAX_PATTERN: usize = 512 * 4;
const MAX_TEXT: usize = 64 * 1024;
const MAX_MATCHES: usize = 10_001;
type CacheEntry = (String, bool, bool, Result<Arc<Regex>, i32>);
static CACHE: LazyLock<Mutex<VecDeque<CacheEntry>>> = LazyLock::new(|| Mutex::new(VecDeque::new()));

fn compiled(pattern: &str, case_sensitive: bool, literal: bool) -> Result<Arc<Regex>, i32> {
    let mut cache = CACHE.lock().map_err(|_| -1)?;
    if let Some(index) = cache.iter().position(|(p, case, plain, _)| {
        p == pattern && *case == case_sensitive && *plain == literal
    }) {
        let entry = cache.remove(index).expect("cache index");
        let regex = entry.3.clone();
        cache.push_back(entry);
        return regex;
    }
    let regex = if pattern.is_empty() || pattern.chars().count() > 512 {
        Err(-1)
    } else {
        let escaped;
        let expression = if literal {
            escaped = regex::escape(pattern);
            &escaped
        } else {
            pattern
        };
        RegexBuilder::new(expression)
            .case_insensitive(!case_sensitive)
            .size_limit(512 * 1024)
            .dfa_size_limit(256 * 1024)
            .build()
            .map_err(|_| -1)
            .and_then(|regex| {
                if regex.is_match("") {
                    Err(-2)
                } else {
                    Ok(Arc::new(regex))
                }
            })
    };
    if cache.len() == 96 {
        cache.pop_front();
    }
    cache.push_back((pattern.to_owned(), case_sensitive, literal, regex.clone()));
    regex
}

/// Returns the number of nonempty ranges, or a negative validation status.
/// Ranges use Dart string (UTF-16) offsets. A null text and zero length only compile.
///
/// # Safety
/// Input pointers must be readable for their lengths and out writable for capacity * 2 u32s.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxide_terminal_regex(
    pattern: *const u8,
    pattern_len: usize,
    case_sensitive: u8,
    literal: u8,
    text: *const u8,
    text_len: usize,
    capture: usize,
    out: *mut u32,
    capacity: usize,
) -> i32 {
    if pattern.is_null() || pattern_len == 0 || pattern_len > MAX_PATTERN || text_len > MAX_TEXT {
        return -1;
    }
    let Ok(pattern) = str::from_utf8(unsafe { slice::from_raw_parts(pattern, pattern_len) }) else {
        return -1;
    };
    let regex = match compiled(pattern, case_sensitive != 0, literal != 0) {
        Ok(regex) => regex,
        Err(status) => return status,
    };
    if text_len == 0 || capacity == 0 {
        return 0;
    }
    if text.is_null() || out.is_null() || capacity > MAX_MATCHES {
        return -1;
    }
    let Ok(text) = str::from_utf8(unsafe { slice::from_raw_parts(text, text_len) }) else {
        return -1;
    };
    let out = unsafe { slice::from_raw_parts_mut(out, capacity * 2) };
    let mut byte = 0;
    let mut utf16 = 0;
    let mut count = 0;
    let mut record = |hit: Match<'_>| {
        if !hit.is_empty() {
            utf16 += text[byte..hit.start()].encode_utf16().count();
            out[2 * count] = utf16 as u32;
            utf16 += hit.as_str().encode_utf16().count();
            out[2 * count + 1] = utf16 as u32;
            byte = hit.end();
            count += 1;
        }
        count == capacity
    };
    if capture == 0 {
        for hit in regex.find_iter(text) {
            if record(hit) {
                break;
            }
        }
    } else {
        for hit in regex.captures_iter(text).filter_map(|set| set.get(capture)) {
            if record(hit) {
                break;
            }
        }
    }
    count as i32
}
