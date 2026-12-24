import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxideterm_mobile/terminal/native_codec.dart';

void main() {
  test('rejects labels outside the supported set', () {
    expect(() => NativeCodec('utf8x'), throwsFormatException);
    expect(() => NativeCodec(''), throwsFormatException);
  });

  test('gbk decode buffers partial sequences across chunks', () {
    final codec = NativeCodec('gbk');
    addTearDown(codec.dispose);
    expect(codec.decode([0xd6]), isEmpty);
    expect(utf8.decode(codec.decode([0xd0, 0xce, 0xc4])), '中文');
  });

  test('decode replaces invalid bytes without throwing', () {
    final codec = NativeCodec('utf-8');
    addTearDown(codec.dispose);
    expect(utf8.decode(codec.decode([0x61, 0xff])), 'a\uFFFD');
  });

  test('a foreign BOM does not switch the configured UTF-8 decoder', () {
    final codec = NativeCodec('utf-8');
    addTearDown(codec.dispose);
    expect(
      utf8.decode(codec.decode([0xff, 0xfe, 0x41, 0x42])),
      '\uFFFD\uFFFDAB',
    );
  });

  test('encode replaces unmappable characters with question marks', () {
    final codec = NativeCodec('gbk');
    addTearDown(codec.dispose);
    expect(codec.encode('A😀B'), [0x41, 0x3f, 0x42]);
    expect(codec.encode('中'), [0xd6, 0xd0]);
  });

  test('gb18030 keeps desktop euro and private-use mappings', () {
    final codec = NativeCodec('gb18030');
    addTearDown(codec.dispose);
    expect(utf8.decode(codec.decode([0x80])), '€');
    expect(
      utf8.decode(codec.decode([0xa7, 0xf6])),
      String.fromCharCode(0xE7B3),
    );
    expect(codec.encode('€'), [0xa2, 0xe3]);
  });

  test('disposed codecs reject further calls', () {
    final codec = NativeCodec('utf-8');
    codec.dispose();
    expect(() => codec.decode([0x61]), throwsStateError);
    expect(() => codec.decode(const []), throwsStateError);
    expect(() => codec.encode('a'), throwsStateError);
    expect(() => codec.encode(''), throwsStateError);
    // A repeated dispose must stay a no-op rather than double-freeing.
    codec.dispose();
  });

  test('empty chunks are valid inputs', () {
    final codec = NativeCodec('big5');
    addTearDown(codec.dispose);
    expect(codec.decode(const []), isEmpty);
    expect(codec.encode(''), isEmpty);
  });
}
