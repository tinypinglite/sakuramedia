import 'dart:convert';
import 'dart:typed_data';

import 'package:enough_convert/enough_convert.dart';

const GbkCodec _gbkLaxCodec = GbkCodec(allowInvalid: true);
final RegExp _errorPagePattern = RegExp(
  r'^\s*(<\?xml|<error>|<!doctype html|<html)',
  caseSensitive: false,
);

/// 解码外挂或在线字幕字节：
/// 1. 识别 UTF-16LE / UTF-16BE BOM；
/// 2. 尝试严格 UTF-8（剥离可选 BOM）；
/// 3. 失败后回退 GBK；
/// 4. 拒绝 XML/HTML 错误页；[allowEmpty] 为 false 时同时拒绝空内容。
String decodeSubtitleBytes(Uint8List bytes, {bool allowEmpty = false}) {
  String text;
  if (_hasBom(bytes, 0xFF, 0xFE)) {
    text = _decodeUtf16(bytes, Endian.little);
  } else if (_hasBom(bytes, 0xFE, 0xFF)) {
    text = _decodeUtf16(bytes, Endian.big);
  } else {
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = _gbkLaxCodec.decode(bytes);
    }
    if (text.startsWith('\uFEFF')) text = text.substring(1);
  }
  if (text.trim().isEmpty) {
    if (allowEmpty) return '';
    throw const FormatException('Subtitle payload is empty');
  }
  if (_errorPagePattern.hasMatch(text)) {
    throw const FormatException('Subtitle URL returned an XML/HTML error page');
  }
  return text;
}

bool _hasBom(Uint8List bytes, int first, int second) =>
    bytes.length >= 2 && bytes[0] == first && bytes[1] == second;

String _decodeUtf16(Uint8List bytes, Endian endian) {
  final view = ByteData.sublistView(bytes, 2);
  final codeUnitCount = view.lengthInBytes ~/ 2;
  final codeUnits = Uint16List(codeUnitCount);
  for (var i = 0; i < codeUnitCount; i++) {
    codeUnits[i] = view.getUint16(i * 2, endian);
  }
  return String.fromCharCodes(codeUnits);
}
