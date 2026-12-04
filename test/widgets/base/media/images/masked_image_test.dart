import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

void main() {
  late SessionStore sessionStore;

  setUp(() async {
    imageCache.clear();
    imageCache.clearLiveImages();
    debugRemoteImageOverrides.clear();
    sessionStore = SessionStore.inMemory();
    await sessionStore.saveBaseUrl('https://api.example.com');
  });

  tearDown(() {
    debugRemoteImageOverrides.clear();
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  testWidgets('默认 keepPreviousFrame=false 时换 URL 立刻回占位，不残留旧图', (tester) async {
    final imageA = (await tester.runAsync(
      () => createTestImage(width: 4, height: 4),
    ))!;
    final imageB = (await tester.runAsync(
      () => createTestImage(width: 6, height: 6),
    ))!;
    final providerA = _CompletableImageProvider();
    final providerB = _CompletableImageProvider();
    debugRemoteImageOverrides['https://api.example.com/covers/a.jpg'] =
        providerA;
    debugRemoteImageOverrides['https://api.example.com/covers/b.jpg'] =
        providerB;

    await _pumpUrl(tester, sessionStore, url: '/covers/a.jpg');
    expect(find.byKey(const ValueKey<String>('placeholder')), findsOneWidget);

    providerA.complete(imageA);
    await tester.pumpAndSettle();
    expect(find.byType(RawImage), findsOneWidget);
    expect(
      tester.widget<RawImage>(find.byType(RawImage)).image?.width,
      imageA.width,
    );

    await _pumpUrl(tester, sessionStore, url: '/covers/b.jpg');
    expect(find.byKey(const ValueKey<String>('previous-image')), findsNothing);
    expect(find.byType(RawImage), findsNothing);
    expect(find.byKey(const ValueKey<String>('placeholder')), findsOneWidget);

    providerB.complete(imageB);
    await tester.pumpAndSettle();
    expect(find.byType(RawImage), findsOneWidget);
    expect(
      tester.widget<RawImage>(find.byType(RawImage)).image?.width,
      imageB.width,
    );
  });

  testWidgets('keepPreviousFrame=true 时换 URL 在新图加载期间保留旧图，就绪后切换新图', (
    tester,
  ) async {
    final imageA = (await tester.runAsync(
      () => createTestImage(width: 4, height: 4),
    ))!;
    final imageB = (await tester.runAsync(
      () => createTestImage(width: 6, height: 6),
    ))!;
    final providerA = _CompletableImageProvider();
    final providerB = _CompletableImageProvider();
    debugRemoteImageOverrides['https://api.example.com/covers/a.jpg'] =
        providerA;
    debugRemoteImageOverrides['https://api.example.com/covers/b.jpg'] =
        providerB;

    await _pumpUrl(
      tester,
      sessionStore,
      url: '/covers/a.jpg',
      keepPreviousFrame: true,
    );
    providerA.complete(imageA);
    await tester.pumpAndSettle();

    await _pumpUrl(
      tester,
      sessionStore,
      url: '/covers/b.jpg',
      keepPreviousFrame: true,
    );
    expect(
      find.byKey(const ValueKey<String>('previous-image')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('placeholder')), findsNothing);
    expect(
      tester
          .widget<RawImage>(
            find.descendant(
              of: find.byKey(const ValueKey<String>('previous-image')),
              matching: find.byType(RawImage),
            ),
          )
          .image
          ?.width,
      imageA.width,
    );

    providerB.complete(imageB);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('previous-image')), findsNothing);
    expect(
      tester.widget<RawImage>(find.byType(RawImage)).image?.width,
      imageB.width,
    );
  });
}

Future<void> _pumpUrl(
  WidgetTester tester,
  SessionStore sessionStore, {
  required String url,
  bool keepPreviousFrame = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionStoreProvider.overrideWithValue(sessionStore)],
      child: MaterialApp(
        theme: sakuraDesktopThemeData,
        home: Scaffold(
          body: SizedBox(
            width: 120,
            height: 160,
            child: MaskedImage(url: url, keepPreviousFrame: keepPreviousFrame),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

class _CompletableImageProvider
    extends ImageProvider<_CompletableImageProvider> {
  final Completer<ImageInfo> _completer = Completer<ImageInfo>();

  void complete(ui.Image image) {
    if (!_completer.isCompleted) {
      _completer.complete(ImageInfo(image: image));
    }
  }

  @override
  Future<_CompletableImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<_CompletableImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _CompletableImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(_completer.future);
  }

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}
