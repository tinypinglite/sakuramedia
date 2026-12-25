import 'dart:convert';
import 'dart:typed_data';

import 'package:enough_convert/enough_convert.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/core/media/subtitle_text_decoder.dart';

Uint8List _encodeUtf16(String text, {required Endian endian}) {
  final units = text.codeUnits;
  final bytes = Uint8List(2 + units.length * 2);
  bytes[0] = endian == Endian.little ? 0xFF : 0xFE;
  bytes[1] = endian == Endian.little ? 0xFE : 0xFF;
  final data = ByteData.sublistView(bytes, 2);
  for (var i = 0; i < units.length; i++) {
    data.setUint16(i * 2, units[i], endian);
  }
  return bytes;
}

void main() {
  test('支持 UTF-8、UTF-8 BOM、UTF-16LE/BE BOM 与 GBK 解码', () {
    const body = '1\n00:00:01,000 --> 00:00:02,000\n你好，謝謝！\n';
    for (final bytes in [
      Uint8List.fromList(utf8.encode(body)),
      Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(body)]),
      _encodeUtf16(body, endian: Endian.little),
      _encodeUtf16(body, endian: Endian.big),
      Uint8List.fromList(const GbkCodec().encode(body)),
    ]) {
      expect(decodeSubtitleBytes(bytes), body);
    }
  });

  test('拒绝空内容与 XML/HTML 错误页；allowEmpty 仅放行空内容', () {
    for (final text in ['', '   \n\t  ']) {
      final bytes = Uint8List.fromList(utf8.encode(text));
      expect(() => decodeSubtitleBytes(bytes), throwsFormatException);
      expect(decodeSubtitleBytes(bytes, allowEmpty: true), '');
    }
    for (final text in [
      '<?xml version="1.0"?><Error/>',
      '<!DOCTYPE html>',
      '<html><body>404</body></html>',
    ]) {
      final bytes = Uint8List.fromList(utf8.encode(text));
      expect(() => decodeSubtitleBytes(bytes), throwsFormatException);
      expect(
        () => decodeSubtitleBytes(bytes, allowEmpty: true),
        throwsFormatException,
      );
    }
  });
}
