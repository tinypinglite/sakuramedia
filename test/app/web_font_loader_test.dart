import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/app/web_font_loader.dart';
import 'package:sakuramedia/theme/app_text.dart';

void main() {
  test('skips fetching when disabled (non-web platforms)', () async {
    var fetchCalls = 0;
    var registerCalls = 0;

    await loadWebUiFonts(
      enabled: false,
      baseUri: Uri.parse('https://example.com/'),
      fetchBytes: (_) async {
        fetchCalls += 1;
        return const <int>[1, 2, 3];
      },
      registerFonts: (_, _) async {
        registerCalls += 1;
      },
    );

    expect(fetchCalls, 0);
    expect(registerCalls, 0);
  });

  test(
    'loads all weights in parallel under kAppWebFontFamily with compact ByteData',
    () async {
      final startedUris = <Uri>[];
      final completers = <Uri, Completer<List<int>>>{};
      String? registeredFamily;
      List<ByteData>? registeredFonts;

      // 故意返回带非零 offsetInBytes 的视图，验证 loader 会拷贝成紧凑 buffer。
      final backing = Uint8List.fromList(<int>[99, 1, 2, 3, 4, 88]);
      final slicedView = Uint8List.sublistView(backing, 1, 5);

      final future = loadWebUiFonts(
        enabled: true,
        baseUri: Uri.parse('https://example.com/#/login'),
        fetchBytes: (uri) {
          startedUris.add(uri);
          final completer = Completer<List<int>>();
          completers[uri] = completer;
          return completer.future;
        },
        registerFonts: (family, fonts) async {
          registeredFamily = family;
          registeredFonts = fonts;
        },
      );

      // 三档字重必须在任意一个完成前就全部发起请求。
      expect(startedUris, hasLength(kWebUiFontPaths.length));
      expect(
        startedUris.map((uri) => uri.toString()).toList(),
        kWebUiFontPaths.map((path) => 'https://example.com/$path').toList(),
      );

      for (final completer in completers.values) {
        completer.complete(slicedView);
      }
      await future;

      expect(registeredFamily, kAppWebFontFamily);
      expect(registeredFonts, hasLength(kWebUiFontPaths.length));
      for (final data in registeredFonts!) {
        expect(data.offsetInBytes, 0);
        expect(data.lengthInBytes, 4);
        expect(data.buffer.lengthInBytes, 4);
        expect(data.buffer.asUint8List(), <int>[1, 2, 3, 4]);
      }
    },
  );

  test('resolves font URLs relative to subpath base URI', () async {
    final requested = <String>[];

    await loadWebUiFonts(
      enabled: true,
      baseUri: Uri.parse('https://example.com/sakuramedia/demo/'),
      fetchBytes: (uri) async {
        requested.add(uri.toString());
        return const <int>[10, 20];
      },
      registerFonts: (_, _) async {},
    );

    expect(
      requested,
      kWebUiFontPaths
          .map((path) => 'https://example.com/sakuramedia/demo/$path')
          .toList(),
    );
  });

  test('registers weights that succeeded when one fetch fails', () async {
    List<ByteData>? registeredFonts;

    await loadWebUiFonts(
      enabled: true,
      baseUri: Uri.parse('https://example.com/'),
      fetchBytes: (uri) async {
        if (uri.path.endsWith('medium.woff2')) {
          throw StateError('network error');
        }
        return <int>[uri.path.length];
      },
      registerFonts: (_, fonts) async {
        registeredFonts = fonts;
      },
    );

    expect(registeredFonts, hasLength(2));
  });

  test('degrades cleanly without throwing when all fetches fail', () async {
    var registerCalled = false;

    await expectLater(
      loadWebUiFonts(
        enabled: true,
        baseUri: Uri.parse('https://example.com/'),
        fetchBytes: (_) async => throw StateError('offline'),
        registerFonts: (_, _) async {
          registerCalled = true;
        },
      ),
      completes,
    );

    expect(registerCalled, isFalse);
  });
}
