import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/playlists/widgets/playlist_banner_card.dart';
import 'package:sakuramedia/widgets/base/feedback/app_skeletonizer.dart';

import '../../../support/pump_with_providers.dart';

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
}
