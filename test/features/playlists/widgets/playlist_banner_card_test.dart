import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/config/app_image_config.dart';
import 'package:sakuramedia/core/media/app_image_provider.dart';
import 'package:sakuramedia/core/session/providers/session_store_provider.dart';
import 'package:sakuramedia/core/session/session_store.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_banner_card.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface_style.dart';
import 'package:sakuramedia/widgets/base/media/images/masked_image.dart';

import '../../../support/pump_with_providers.dart';

final Uint8List _k1x1Png = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, //
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, //
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, //
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, //
  0x42, 0x60, 0x82,
]);

void main() {
  testWidgets('PlaylistBannerCard 圆角描边绘制在前景层且光栅化后无外圈暗晕', (tester) async {
    final key = GlobalKey();
    const outerBg = Color(0xFFDCD8D8);

    await pumpWithProviders(
      tester,
      mobile: false,
      home: Center(
        child: RepaintBoundary(
          key: key,
          child: const ColoredBox(
            color: outerBg,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 240,
                child: PlaylistBannerCard(title: '我的收藏'),
              ),
            ),
          ),
        ),
      ),
    );

    final bannerFinder = find.byType(PlaylistBannerCard);
    final borderBoxes = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: bannerFinder,
            matching: find.byType(DecoratedBox),
          ),
        )
        .where((box) {
          final decoration = box.decoration;
          return decoration is BoxDecoration && decoration.border != null;
        })
        .toList();

    expect(borderBoxes, hasLength(1));
    expect(borderBoxes.single.position, DecorationPosition.foreground);
    expect(
      find.descendant(of: bannerFinder, matching: find.byType(ClipRRect)),
      findsOneWidget,
    );

    // 实测 2x 渲染下的左下圆角（最深渐变处）无暗晕且保留浅色描边峰值。
    const dpr = 2.0;
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(
      () => boundary.toImage(pixelRatio: dpr),
    );
    final bytes = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final width = image!.width;
    final height = image.height;
    final data = bytes!.buffer.asUint8List();

    int lumAt(int x, int y) {
      final offset = (y * width + x) * 4;
      return (data[offset] + data[offset + 1] + data[offset + 2]) ~/ 3;
    }

    final left = (16 * dpr).round();
    final bottom = height - (16 * dpr).round();
    final span = (16 * dpr).round();
    final bgLum = lumAt(0, 0);

    for (var dy = 1; dy < span - 1; dy++) {
      final y = bottom - 1 - dy;
      final row = <int>[for (var dx = 0; dx < span; dx++) lumAt(left + dx, y)];
      var peakIdx = 0;
      for (var i = 1; i < row.length; i++) {
        if (row[i] >= row[peakIdx]) peakIdx = i;
      }
      for (var i = 0; i < peakIdx; i++) {
        expect(
          row[i],
          greaterThanOrEqualTo(bgLum),
          reason: '左下圆角 dy=$dy dx=$i 出现外圈暗晕(${row[i]} < bg=$bgLum)',
        );
      }
      expect(row[peakIdx], greaterThan(bgLum));
    }
    image.dispose();
  });

  testWidgets('PlaylistBannerCard 在骨架态下正常渲染', (tester) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: const AppSkeletonizer(
        enabled: true,
        child: PlaylistBannerCard(title: '骨架占位'),
      ),
    );

    expect(find.byType(PlaylistBannerCard), findsOneWidget);
  });

  testWidgets('PlaylistBannerCard 在扁平风格下仍使用与液态玻璃一致的高斯模糊背景', (tester) async {
    const coverUrl = 'https://api.example.com/covers/playlist.jpg';
    final originalEnableBlur = AppImageConfig.enableBlur;
    AppImageConfig.enableBlur = false;
    final sessionStore = SessionStore.inMemory();
    addTearDown(sessionStore.dispose);
    debugRemoteImageOverrides[coverUrl] = MemoryImage(_k1x1Png);
    addTearDown(() {
      AppImageConfig.enableBlur = originalEnableBlur;
      debugRemoteImageOverrides.clear();
      imageCache.clear();
      imageCache.clearLiveImages();
    });

    await pumpWithProviders(
      tester,
      mobile: true,
      overrides: [sessionStoreProvider.overrideWithValue(sessionStore)],
      home: const AppSurfaceStyleScope(
        style: AppSurfaceStyle.flat,
        child: PlaylistBannerCard(title: '我的收藏', coverImageUrl: coverUrl),
      ),
    );
    await tester.pump();

    final filtered = tester.widget<ImageFiltered>(find.byType(ImageFiltered));
    expect(filtered.enabled, isTrue);
    expect(filtered.imageFilter, ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14));
    final image = tester.widget<MaskedImage>(find.byType(MaskedImage));
    expect(image.memCacheWidth, 128);
    expect(image.filterQuality, FilterQuality.high);
  });
}
