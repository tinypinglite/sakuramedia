import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_bordered_clip.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_left_cover_card.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_settings_group.dart';
import 'package:sakuramedia/widgets/base/layout/cards/app_tinted_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';

import '../../../../support/pump_with_providers.dart';

bool _hasBorder(Decoration decoration) => switch (decoration) {
  BoxDecoration(:final border) => border != null,
  ShapeDecoration(:final shape) => switch (shape) {
    OutlinedBorder(:final side) => side != BorderSide.none,
    _ => false,
  },
  _ => false,
};

void _expectShellBorderInForeground(
  WidgetTester tester, {
  required Finder scope,
  required Type clipType,
}) {
  final clip = find.descendant(of: scope, matching: find.byType(clipType));
  expect(clip, findsOneWidget);

  final shellBoxes = tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: scope,
          matching: find.ancestor(
            of: clip,
            matching: find.byType(DecoratedBox),
          ),
        ),
      )
      .where((box) => _hasBorder(box.decoration))
      .toList();

  expect(shellBoxes, isNotEmpty);
  for (final box in shellBoxes) {
    expect(box.position, DecorationPosition.foreground);
  }
}

void main() {
  testWidgets('AppBorderedClip 在 1x 与 2x 渲染下圆角实色描边连续且无外圈暗晕', (tester) async {
    const bg = Color(0xFFDCD8D8);
    const border = Color(0xFFE5E5E5);
    const card = Color(0xFF28282B);
    final radius = BorderRadius.circular(16);

    for (final dpr in <double>[1.0, 2.0]) {
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: bg,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: bg,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: AppBorderedClip(
                      width: 80,
                      height: 60,
                      borderRadius: radius,
                      borderColor: border,
                      child: const ColoredBox(color: card),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => boundary.toImage(pixelRatio: dpr),
      );
      final bytes = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final width = image!.width;
      final data = bytes!.buffer.asUint8List();

      int lumAt(int x, int y) {
        final offset = (y * width + x) * 4;
        return (data[offset] + data[offset + 1] + data[offset + 2]) ~/ 3;
      }

      final origin = (8 * dpr).round();
      final span = (16 * dpr).round();
      final bgLum = lumAt(0, 0);

      for (var dy = 1; dy < span - 1; dy++) {
        final row = <int>[
          for (var dx = 0; dx < span; dx++) lumAt(origin + dx, origin + dy),
        ];
        var peakIdx = 0;
        for (var i = 1; i < row.length; i++) {
          if (row[i] >= row[peakIdx]) peakIdx = i;
        }
        // 外圈到边框峰值之间不允许出现比背景更暗的 conflation 暗晕像素。
        for (var i = 0; i < peakIdx; i++) {
          expect(
            row[i],
            greaterThanOrEqualTo(bgLum),
            reason: 'dpr=$dpr dy=$dy dx=$i 出现暗晕(${row[i]} < bg=$bgLum)',
          );
        }
        // 圆角弧段本身必须保留可见浅色描边，不被深色卡片盖断。
        if (dpr >= 2.0) {
          expect(
            row[peakIdx],
            greaterThan(bgLum),
            reason: 'dpr=$dpr dy=$dy 圆角弧段缺少描边峰值',
          );
        }
      }
      image.dispose();
    }
  });

  testWidgets('AppCoverCard 在常态与选中态均把圆角边框画在前景层', (tester) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: Row(
        children: const <Widget>[
          SizedBox(
            width: 160,
            child: AppCoverCard(
              key: Key('normal-cover-card'),
              coverAspectRatio: 16 / 9,
              cover: ColoredBox(color: Colors.black),
            ),
          ),
          SizedBox(
            width: 160,
            child: AppCoverCard(
              key: Key('selected-cover-card'),
              coverAspectRatio: 16 / 9,
              selectionMode: true,
              isSelected: true,
              cover: ColoredBox(color: Colors.black),
            ),
          ),
        ],
      ),
    );

    _expectShellBorderInForeground(
      tester,
      scope: find.byKey(const Key('normal-cover-card')),
      clipType: ClipRRect,
    );
    _expectShellBorderInForeground(
      tester,
      scope: find.byKey(const Key('selected-cover-card')),
      clipType: ClipRRect,
    );
  });

  testWidgets('AppLeftCoverCard 在常态与选中态均把圆角边框画在前景层', (tester) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: Column(
        children: const <Widget>[
          AppLeftCoverCard(
            key: Key('normal-left-cover-card'),
            coverWidth: 80,
            bodyMinHeight: 80,
            cover: ColoredBox(color: Colors.black),
            body: Text('normal'),
          ),
          AppLeftCoverCard(
            key: Key('selected-left-cover-card'),
            coverWidth: 80,
            bodyMinHeight: 80,
            selected: true,
            cover: ColoredBox(color: Colors.black),
            body: Text('selected'),
          ),
        ],
      ),
    );

    _expectShellBorderInForeground(
      tester,
      scope: find.byKey(const Key('normal-left-cover-card')),
      clipType: ClipRRect,
    );
    _expectShellBorderInForeground(
      tester,
      scope: find.byKey(const Key('selected-left-cover-card')),
      clipType: ClipRRect,
    );
  });

  testWidgets('AppSettingsGroup、AppTintedSurface、扁平与高对比度 AppSurface 把边框画在前景层', (
    tester,
  ) async {
    await pumpWithProviders(
      tester,
      mobile: false,
      home: Column(
        children: <Widget>[
          const AppSettingsGroup(
            children: <Widget>[AppSettingCell(title: '设置项')],
          ),
          const AppTintedSurface(child: Text('概览')),
          const AppSurfaceStyleScope(
            style: AppSurfaceStyle.flat,
            child: AppSurface(
              key: Key('flat-surface'),
              role: AppSurfaceRole.surface,
              child: Text('扁平表面'),
            ),
          ),
          MediaQuery(
            data: const MediaQueryData(highContrast: true),
            child: const AppSurfaceStyleScope(
              style: AppSurfaceStyle.liquid,
              child: AppSurface(
                key: Key('high-contrast-surface'),
                role: AppSurfaceRole.surface,
                child: Text('高对比度表面'),
              ),
            ),
          ),
        ],
      ),
    );

    _expectShellBorderInForeground(
      tester,
      scope: find.byType(AppSettingsGroup),
      clipType: ClipRRect,
    );
    _expectShellBorderInForeground(
      tester,
      scope: find.byType(AppTintedSurface),
      clipType: ClipRSuperellipse,
    );
    _expectShellBorderInForeground(
      tester,
      scope: find.byKey(const Key('flat-surface')),
      clipType: ClipRRect,
    );
    _expectShellBorderInForeground(
      tester,
      scope: find.byKey(const Key('high-contrast-surface')),
      clipType: ClipRRect,
    );
  });
}
