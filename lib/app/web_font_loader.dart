import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sakuramedia/theme/app_text.dart';

const List<String> kWebUiFontPaths = <String>[
  'fonts/ui/sakura-sans-regular.woff2',
  'fonts/ui/sakura-sans-medium.woff2',
  'fonts/ui/sakura-sans-semibold.woff2',
];

typedef WebFontBytesFetcher = Future<List<int>> Function(Uri uri);
typedef WebFontRegistrar = Future<void> Function(
  String family,
  List<ByteData> fonts,
);

/// Web 端并行加载 `web/fonts/ui/` 中的三档字重并注册到 [kAppWebFontFamily]。
///
/// 原生端直接跳过，避免把 Web 字体塞进安装包；加载失败时静默降级到内置回退字体。
Future<void> loadWebUiFonts({
  bool enabled = kIsWeb,
  Uri? baseUri,
  WebFontBytesFetcher? fetchBytes,
  WebFontRegistrar? registerFonts,
}) async {
  if (!enabled) {
    return;
  }

  final resolvedBase = baseUri ?? Uri.base;
  final ownDio = fetchBytes == null
      ? Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
            responseType: ResponseType.bytes,
          ),
        )
      : null;

  Future<List<int>> fetch(Uri uri) async {
    if (fetchBytes != null) {
      return fetchBytes(uri);
    }
    final response = await ownDio!.getUri<List<int>>(uri);
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw StateError('Empty font response from $uri');
    }
    return data;
  }

  final loadedFonts = <ByteData>[];
  try {
    final results = await Future.wait(
      kWebUiFontPaths.map((relativePath) async {
        final uri = resolvedBase.resolve(relativePath);
        try {
          final bytes = await fetch(uri);
          // CanvasKit 3.47.9 的 MakeFreeTypeFaceFromData 直接读取 list.buffer，
          // 不按 offsetInBytes/lengthInBytes 切片，这里必须拷贝为紧凑 buffer。
          final compact = Uint8List.fromList(bytes);
          return compact.buffer.asByteData();
        } catch (error) {
          if (kDebugMode) {
            debugPrint('Failed to fetch web UI font $uri: $error');
          }
          return null;
        }
      }),
    );
    for (final data in results) {
      if (data != null && data.lengthInBytes > 0) {
        loadedFonts.add(data);
      }
    }
  } finally {
    ownDio?.close();
  }

  if (loadedFonts.isEmpty) {
    return;
  }

  try {
    if (registerFonts != null) {
      await registerFonts(kAppWebFontFamily, loadedFonts);
    } else {
      final loader = FontLoader(kAppWebFontFamily);
      for (final data in loadedFonts) {
        loader.addFont(Future<ByteData>.value(data));
      }
      await loader.load();
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Failed to register web UI fonts: $error');
    }
  }
}
