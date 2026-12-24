use encoding_rs::{CoderResult, Encoder, EncoderResult, Encoding};
use std::{slice, str};

/// Stateful streaming codec mirroring the desktop `oxideterm-terminal-encoding`
/// semantics: the decoder buffers partial multi-byte sequences across chunks
/// and replaces invalid bytes, while the encoder sends `?` for characters the
/// encoding cannot represent instead of HTML numeric character references.
pub struct Codec {
    decoder: encoding_rs::Decoder,
    encoder: Encoder,
}

// Exact set the app exposes; Encoding::for_label silently falls back to
// UTF-8 for unknown labels, so typos must not masquerade as a valid choice.
fn lookup(label: &[u8]) -> Option<&'static Encoding> {
    let lowered: Vec<u8> = label.iter().map(|b| b.to_ascii_lowercase()).collect();
    const SUPPORTED: &[&[u8]] = &[
        b"utf-8",
        b"gbk",
        b"gb18030",
        b"big5",
        b"shift_jis",
        b"shift-jis",
        b"euc-jp",
        b"euc-kr",
        b"windows-1252",
    ];
    if !SUPPORTED.iter().any(|name| *name == lowered.as_slice()) {
        return None;
    }
    Encoding::for_label_no_replacement(&lowered)
}

fn write_out(out: *mut *mut u8, out_len: *mut usize, mut bytes: Vec<u8>) -> i32 {
    if out.is_null() || out_len.is_null() {
        return -2;
    }
    bytes.shrink_to_fit();
    let len = bytes.len();
    let ptr = Box::into_raw(bytes.into_boxed_slice()) as *mut u8;
    unsafe {
        *out = ptr;
        *out_len = len;
    }
    0
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxide_encoding_codec_new(
    label: *const u8,
    label_len: usize,
) -> *mut Codec {
    if label.is_null() || label_len == 0 || label_len > 64 {
        return std::ptr::null_mut();
    }
    match lookup(unsafe { slice::from_raw_parts(label, label_len) }) {
        Some(encoding) => Box::into_raw(Box::new(Codec {
            decoder: encoding.new_decoder_with_bom_removal(),
            encoder: encoding.new_encoder(),
        })),
        None => std::ptr::null_mut(),
    }
}

/// Decodes one stream chunk into UTF-8. The returned buffer is owned by the
/// caller and must be released with `oxide_encoding_buffer_free`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxide_encoding_codec_decode(
    codec: *mut Codec,
    input: *const u8,
    input_len: usize,
    out: *mut *mut u8,
    out_len: *mut usize,
) -> i32 {
    if codec.is_null() || out.is_null() || out_len.is_null() {
        return -2;
    }
    if input.is_null() && input_len > 0 {
        return -2;
    }
    let codec = unsafe { &mut *codec };
    let src: &[u8] = if input_len == 0 {
        &[]
    } else {
        unsafe { slice::from_raw_parts(input, input_len) }
    };
    let mut dst: String = String::with_capacity(src.len() + 8);
    let mut remaining = src;
    loop {
        // decode_to_string only fills the existing spare capacity and returns
        // OutputFull with the consumed byte count; expanding encodings (GBK,
        // malformed UTF-8) exceed the initial estimate, so keep feeding the
        // unconsumed tail until the chunk is drained. last=false makes the
        // decoder buffer partial sequences across chunks instead of erroring.
        let (result, read, _) = codec.decoder.decode_to_string(remaining, &mut dst, false);
        remaining = &remaining[read..];
        match result {
            CoderResult::InputEmpty => break,
            CoderResult::OutputFull => dst.reserve(remaining.len().saturating_mul(3) + 8),
        }
    }
    write_out(out, out_len, dst.into_bytes())
}

/// Encodes a UTF-8 chunk into the configured legacy encoding, replacing
/// unmappable characters with `?` exactly like the desktop runtime.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxide_encoding_codec_encode(
    codec: *mut Codec,
    utf8: *const u8,
    utf8_len: usize,
    out: *mut *mut u8,
    out_len: *mut usize,
) -> i32 {
    if codec.is_null() || out.is_null() || out_len.is_null() {
        return -2;
    }
    if utf8.is_null() && utf8_len > 0 {
        return -2;
    }
    let codec = unsafe { &mut *codec };
    let src: &[u8] = if utf8_len == 0 {
        &[]
    } else {
        unsafe { slice::from_raw_parts(utf8, utf8_len) }
    };
    let Ok(mut text) = str::from_utf8(src) else {
        return -3;
    };
    let mut bytes = Vec::with_capacity(src.len().saturating_mul(2) + 8);
    loop {
        let (result, read) = codec
            .encoder
            .encode_from_utf8_to_vec_without_replacement(text, &mut bytes, false);
        text = &text[read..];
        match result {
            EncoderResult::InputEmpty => break,
            EncoderResult::Unmappable(_) => bytes.push(b'?'),
            EncoderResult::OutputFull => bytes.reserve(text.len().saturating_mul(4)),
        }
    }
    write_out(out, out_len, bytes)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxide_encoding_buffer_free(ptr: *mut u8, len: usize) {
    if ptr.is_null() {
        return;
    }
    unsafe { drop(Box::from_raw(slice::from_raw_parts_mut(ptr, len))) };
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn oxide_encoding_codec_free(codec: *mut Codec) {
    if !codec.is_null() {
        unsafe { drop(Box::from_raw(codec)) };
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    unsafe fn decode(label: &[u8], chunks: &[&[u8]]) -> Vec<u8> {
        let codec = unsafe { oxide_encoding_codec_new(label.as_ptr(), label.len()) };
        assert!(!codec.is_null(), "unknown label {label:?}");
        let mut out = Vec::new();
        for chunk in chunks {
            let mut ptr = std::ptr::null_mut();
            let mut len = 0usize;
            let status = unsafe {
                oxide_encoding_codec_decode(codec, chunk.as_ptr(), chunk.len(), &mut ptr, &mut len)
            };
            assert_eq!(status, 0);
            out.extend_from_slice(unsafe { slice::from_raw_parts(ptr, len) });
            unsafe { oxide_encoding_buffer_free(ptr, len) };
        }
        unsafe { oxide_encoding_codec_free(codec) };
        out
    }

    unsafe fn encode(label: &[u8], text: &str) -> Vec<u8> {
        let codec = unsafe { oxide_encoding_codec_new(label.as_ptr(), label.len()) };
        assert!(!codec.is_null());
        let utf8 = text.as_bytes();
        let mut ptr = std::ptr::null_mut();
        let mut len = 0usize;
        let status = unsafe {
            oxide_encoding_codec_encode(codec, utf8.as_ptr(), utf8.len(), &mut ptr, &mut len)
        };
        assert_eq!(status, 0);
        let out = unsafe { slice::from_raw_parts(ptr, len).to_vec() };
        unsafe { oxide_encoding_buffer_free(ptr, len) };
        unsafe { oxide_encoding_codec_free(codec) };
        out
    }

    #[test]
    fn rejects_unknown_labels() {
        assert!(
            unsafe { oxide_encoding_codec_new(b"utf8x".as_ptr(), 5) }.is_null(),
            "utf8x must not silently fall back to UTF-8"
        );
    }

    #[test]
    fn gbk_streams_split_multibyte_across_chunks() {
        // 中 = D6 D0 split across two notifications must decode once.
        let out = unsafe { decode(b"gbk", &[b"a\xd6", b"\xd0"]) };
        assert_eq!(String::from_utf8(out).unwrap(), "a中");
    }

    #[test]
    fn gb18030_handles_pointer_and_special_sequences() {
        // U+E7B3 uses the two-byte 0xA7F6 that GBK lacks.
        let out = unsafe { decode(b"gb18030", &[b"\xa7\xf6"]) };
        assert_eq!(String::from_utf8(out).unwrap(), "\u{e7b3}");
        // Euro sign as the single byte 0x80.
        let out = unsafe { decode(b"gb18030", &[b"\x80"]) };
        assert_eq!(String::from_utf8(out).unwrap(), "€");
        // Four-byte pointer for the supplementary plane emoji.
        let out = unsafe { decode(b"gb18030", &[b"\x94\x39\xfc\x36"]) };
        assert_eq!(String::from_utf8(out).unwrap(), "😀");
        // WHATWG gb18030 maps pointer 7457 to U+E7C7, the desktop baseline.
        let out = unsafe { decode(b"gb18030", &[b"\x81\x35\xf4\x37"]) };
        assert_eq!(String::from_utf8(out).unwrap(), "\u{e7c7}");
        let bytes = unsafe { encode(b"gb18030", "中😀ḿ") };
        assert_eq!(bytes, [0xd6, 0xd0, 0x94, 0x39, 0xfc, 0x36, 0xa8, 0xbc]);
    }

    #[test]
    fn invalid_bytes_become_replacement_and_never_throw() {
        // The trailing e4 b8 is a partial sequence: it must be buffered and
        // completed by the next chunk, while 0xff is replaced.
        let out = unsafe { decode(b"utf-8", &[b"a\xff\xe4\xb8", &[0xad]]) };
        assert_eq!(String::from_utf8(out).unwrap(), "a\u{fffd}中");
    }

    #[test]
    fn expanding_decode_is_not_truncated() {
        // Malformed UTF-8 expands one byte to three (U+FFFD): a 20-byte chunk
        // needs 60 output bytes, more than the initial capacity guess.
        let bad = [0xffu8; 20];
        let out = unsafe { decode(b"utf-8", &[bad.as_slice()]) };
        assert_eq!(String::from_utf8(out).unwrap(), "\u{fffd}".repeat(20));
        // A default-MTU GBK notification of ten characters (20 bytes) expands
        // to 30 UTF-8 bytes, exceeding the initial estimate.
        let gbk = [0xd6u8, 0xd0].repeat(10);
        let out = unsafe { decode(b"gbk", &[gbk.as_slice()]) };
        assert_eq!(String::from_utf8(out).unwrap(), "中".repeat(10));
    }

    #[test]
    fn unmappable_input_encodes_to_question_mark_not_ncr() {
        let bytes = unsafe { encode(b"gbk", "A😀B") };
        assert_eq!(bytes, b"A?B");
        let bytes = unsafe { encode(b"windows-1252", "中") };
        assert_eq!(bytes, b"?");
        let bytes = unsafe { encode(b"euc-jp", "가") };
        assert_eq!(bytes, b"?");
    }

    #[test]
    fn mappable_characters_keep_real_encodings() {
        assert_eq!(unsafe { encode(b"gbk", "中") }, [0xd6, 0xd0]);
        assert_eq!(unsafe { encode(b"shift_jis", "あ") }, [0x82, 0xa0]);
        assert_eq!(unsafe { encode(b"euc-kr", "가") }, [0xb0, 0xa1]);
        assert_eq!(unsafe { encode(b"windows-1252", "é") }, [0xe9]);
        // encoding_rs (the desktop baseline) maps the euro sign through the
        // GBK two-byte plane rather than the single 0x80 byte.
        assert_eq!(unsafe { encode(b"gb18030", "€") }, [0xa2, 0xe3]);
        assert_eq!(
            unsafe { decode(b"gb18030", &[&[0xa2, 0xe3]]) }.as_slice(),
            "€".as_bytes()
        );
        assert_eq!(
            unsafe { decode(b"gb18030", &[&[0x80]]) }.as_slice(),
            "€".as_bytes()
        );
        assert_eq!(unsafe { encode(b"gb18030", "\u{e7b3}") }, [0xa7, 0xf6]);
    }
}
