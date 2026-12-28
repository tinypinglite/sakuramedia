import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/config/app_image_config.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/movies/widgets/movie_plot_thumbnail.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_fullscreen.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_mask.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

void main() {
  late bool originalEnableBlur;
  late SessionStore sessionStore;

  setUp(() async {
    originalEnableBlur = AppImageConfig.enableBlur;
    AppImageMask.debugReset();
    sessionStore = SessionStore.inMemory();
    await sessionStore.saveBaseUrl('https://api.example.com');
  });

  tearDown(() {
    AppImageConfig.enableBlur = originalEnableBlur;
    AppImageMask.debugReset();
    debugRemoteImageOverrides.clear();
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  group('AppImageMask', () {
    test('ensureInitialized 只收录 blur_placeholders 目录下的图片并按会话随机打乱', () async {
      final bundle = _FakeManifestAssetBundle(const <String>[
        'assets/brand/sakuramedia-logo.png',
        'assets/blur_placeholders/README.md',
        'assets/blur_placeholders/.gitkeep',
        'assets/blur_placeholders/.DS_Store',
        'assets/blur_placeholders/nested/ignored.jpg',
        'assets/blur_placeholders/01.jpg',
        'assets/blur_placeholders/02.jpeg',
        'assets/blur_placeholders/03.png',
        'assets/blur_placeholders/04.webp',
      ]);

      await AppImageMask.ensureInitialized(
        bundle: bundle,
        random: math.Random(1),
      );
      expect(AppImageMask.hasImages, isTrue);

      final firstRunPaths = <String>[
        for (var i = 0; i < 12; i++)
          AppImageMask.assetPathFor('/cover/$i.jpg')!,
      ];
      expect(
        firstRunPaths.every(
          (path) => const <String>{
            'assets/blur_placeholders/01.jpg',
            'assets/blur_placeholders/02.jpeg',
            'assets/blur_placeholders/03.png',
            'assets/blur_placeholders/04.webp',
          }.contains(path),
        ),
        isTrue,
      );
      // 同一会话内同一 seed 保持稳定，避免重建闪烁。
      expect(
        AppImageMask.assetPathFor('/cover/0.jpg'),
        equals(firstRunPaths.first),
      );
      expect(AppImageMask.assetPathFor(''), isNull);

      AppImageMask.debugReset();
      await AppImageMask.ensureInitialized(
        bundle: bundle,
        random: math.Random(99),
      );
      final secondRunPaths = <String>[
        for (var i = 0; i < 12; i++)
          AppImageMask.assetPathFor('/cover/$i.jpg')!,
      ];
      expect(secondRunPaths, isNot(equals(firstRunPaths)));
    });

    test('清单不可用时静默回退为空列表', () async {
      await AppImageMask.ensureInitialized(bundle: _FailingAssetBundle());
      expect(AppImageMask.hasImages, isFalse);
      expect(AppImageMask.assetPathFor('/cover.jpg'), isNull);
    });
  });

  group('MaskedImage', () {
    testWidgets('遮罩开启且无本地风景图时不解析远端 provider', (tester) async {
      final provider = _CountingImageProvider();
      debugRemoteImageOverrides['https://api.example.com/cover.jpg'] = provider;
      AppImageConfig.enableBlur = true;

      await _pumpMaskedImage(tester, sessionStore);
      await tester.pump();

      expect(provider.loadCalls, 0);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('遮罩开启且存在本地风景图时不解析远端 provider 并渲染本地资源图', (tester) async {
      final provider = _CountingImageProvider();
      final bundle = _RecordingAssetBundle(rootBundle);
      debugRemoteImageOverrides['https://api.example.com/cover.jpg'] = provider;
      AppImageConfig.enableBlur = true;
      AppImageMask.debugReset(
        assetPaths: const <String>['assets/brand/sakuramedia-logo.png'],
      );

      await _pumpMaskedImage(tester, sessionStore, bundle: bundle);
      await tester.pump();

      expect(provider.loadCalls, 0);
      expect(find.byType(Image), findsOneWidget);
      expect(bundle.loadedKeys, contains('assets/brand/sakuramedia-logo.png'));
    });

    testWidgets('遮罩开启且 URL 为空时不显示风景图', (tester) async {
      AppImageConfig.enableBlur = true;
      AppImageMask.debugReset(
        assetPaths: const <String>['assets/brand/sakuramedia-logo.png'],
      );

      await _pumpMaskedImage(tester, sessionStore, url: '');
      await tester.pump();

      expect(find.byType(Image), findsNothing);
    });

    testWidgets('遮罩关闭时照常解析图片 provider', (tester) async {
      final provider = _CountingImageProvider();
      debugRemoteImageOverrides['https://api.example.com/cover.jpg'] = provider;
      AppImageConfig.enableBlur = false;

      await _pumpMaskedImage(tester, sessionStore);
      await tester.pump();

      expect(provider.loadCalls, greaterThan(0));
    });
  });

  group('MoviePlotThumbnail', () {
    testWidgets('遮罩开启且无本地风景图时不解析图片 provider', (tester) async {
      final provider = _CountingImageProvider();
      AppImageConfig.enableBlur = true;

      await _pumpMoviePlotThumbnail(tester, provider);
      await tester.pump();

      expect(provider.loadCalls, 0);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('遮罩开启且存在本地风景图时不解析远端 provider 并渲染本地资源图', (tester) async {
      final provider = _CountingImageProvider();
      AppImageConfig.enableBlur = true;
      AppImageMask.debugReset(
        assetPaths: const <String>['assets/brand/sakuramedia-logo.png'],
      );

      await _pumpMoviePlotThumbnail(tester, provider);
      await tester.pump();

      expect(provider.loadCalls, 0);
      final image = tester.widget<Image>(find.byType(Image));
      final resolvedProvider = image.image is ResizeImage
          ? (image.image as ResizeImage).imageProvider
          : image.image;
      expect(resolvedProvider, isA<AssetImage>());
      expect(
        (resolvedProvider as AssetImage).assetName,
        'assets/brand/sakuramedia-logo.png',
      );
    });

    testWidgets('遮罩关闭时照常解析图片 provider', (tester) async {
      final provider = _CountingImageProvider();
      AppImageConfig.enableBlur = false;

      await _pumpMoviePlotThumbnail(tester, provider);
      await tester.pump();

      expect(provider.loadCalls, greaterThan(0));
    });
  });

  group('AppPinchToFullscreenImage', () {
    testWidgets('遮罩开启且无本地风景图时不解析原 provider，仍可点击全屏查看纯色遮罩', (tester) async {
      final provider = _CountingImageProvider();
      AppImageConfig.enableBlur = true;

      await _pumpPinchToFullscreenImage(tester, provider);
      await tester.pump();
      expect(provider.loadCalls, 0);

      await tester.tap(find.byKey(const Key('pinch-target')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(provider.loadCalls, 0);
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('遮罩开启且存在本地风景图时不解析原 provider，点击全屏展示本地资源图', (tester) async {
      final provider = _CountingImageProvider();
      AppImageConfig.enableBlur = true;
      AppImageMask.debugReset(
        assetPaths: const <String>['assets/brand/sakuramedia-logo.png'],
      );

      await _pumpPinchToFullscreenImage(
        tester,
        provider,
        url: '/plot/1.jpg',
        galleryItems: const <AppFullscreenImageItem>[
          AppFullscreenImageItem(url: '/plot/1.jpg'),
          AppFullscreenImageItem(url: '/plot/2.jpg'),
        ],
      );
      await tester.pump();
      expect(provider.loadCalls, 0);

      await tester.tap(find.byKey(const Key('pinch-target')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(provider.loadCalls, 0);
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(Image),
        ),
      );
      expect(image.image, isA<AssetImage>());
      expect(
        (image.image as AssetImage).assetName,
        'assets/brand/sakuramedia-logo.png',
      );
    });

    testWidgets('遮罩关闭时照常解析图片 provider', (tester) async {
      final provider = _CountingImageProvider();
      AppImageConfig.enableBlur = false;

      await _pumpPinchToFullscreenImage(tester, provider);
      await tester.pump();

      expect(provider.loadCalls, greaterThan(0));
    });
  });
}

Future<void> _pumpMaskedImage(
  WidgetTester tester,
  SessionStore sessionStore, {
  String url = '/cover.jpg',
  AssetBundle? bundle,
}) {
  Widget app = MaterialApp(
    theme: sakuraDesktopThemeData,
    home: Scaffold(
      body: SizedBox(width: 120, height: 160, child: MaskedImage(url: url)),
    ),
  );
  if (bundle != null) {
    app = DefaultAssetBundle(bundle: bundle, child: app);
  }
  return tester.pumpWidget(
    ProviderScope(
      overrides: [sessionStoreProvider.overrideWithValue(sessionStore)],
      child: app,
    ),
  );
}

Future<void> _pumpMoviePlotThumbnail(
  WidgetTester tester,
  ImageProvider<Object> provider,
) {
  return tester.pumpWidget(
    MaterialApp(
      theme: sakuraDesktopThemeData,
      home: Scaffold(
        body: MoviePlotThumbnail(maxHeight: 100, imageProvider: provider),
      ),
    ),
  );
}

Future<void> _pumpPinchToFullscreenImage(
  WidgetTester tester,
  ImageProvider<Object> provider, {
  String? url,
  List<AppFullscreenImageItem> galleryItems = const <AppFullscreenImageItem>[],
}) {
  return tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: sakuraDesktopThemeData,
        builder: (context, child) => AppImageFullscreenHost(child: child!),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 100,
              height: 100,
              child: AppPinchToFullscreenImage(
                url: url,
                imageProvider: provider,
                fullscreenGalleryItems: galleryItems,
                child: const ColoredBox(
                  key: Key('pinch-target'),
                  color: Colors.blue,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FakeManifestAssetBundle extends CachingAssetBundle {
  _FakeManifestAssetBundle(this.assetKeys);

  final List<String> assetKeys;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      final payload = <String, List<Map<String, Object>>>{
        for (final asset in assetKeys)
          asset: <Map<String, Object>>[
            <String, Object>{'asset': asset},
          ],
      };
      return const StandardMessageCodec().encodeMessage(payload)!;
    }
    throw FlutterError('Unexpected asset key: $key');
  }
}

class _FailingAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => Future<ByteData>.error('unavailable');
}

class _RecordingAssetBundle extends AssetBundle {
  _RecordingAssetBundle(this._delegate);

  final AssetBundle _delegate;
  final List<String> loadedKeys = <String>[];

  @override
  Future<ByteData> load(String key) {
    loadedKeys.add(key);
    return _delegate.load(key);
  }

  @override
  Future<ImmutableBuffer> loadBuffer(String key) {
    loadedKeys.add(key);
    return _delegate.loadBuffer(key);
  }

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) {
    loadedKeys.add(key);
    return _delegate.loadStructuredData<T>(key, parser);
  }
}

class _CountingImageProvider extends ImageProvider<_CountingImageProvider> {
  int loadCalls = 0;

  @override
  Future<_CountingImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_CountingImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _CountingImageProvider key,
    ImageDecoderCallback decode,
  ) {
    loadCalls += 1;
    return OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
  }

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}
