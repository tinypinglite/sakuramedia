import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_filter_popover.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets('opens, selects and closes on outside tap', (tester) async {
    var selected = 0;
    await _pumpMenu(
      tester,
      contentBuilder: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppGlassMenuRow(
            key: const Key('menu-row-1'),
            title: const Text('选项一'),
            onTap: () {
              selected = 1;
              close();
            },
          ),
        ],
      ),
    );

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-panel')), findsOneWidget);

    await tester.tap(find.byKey(const Key('menu-row-1')));
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(find.byKey(const Key('menu-panel')), findsNothing);

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1, 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-panel')), findsNothing);
  });

  testWidgets('escape closes the menu', (tester) async {
    await _pumpMenu(
      tester,
      contentBuilder: (context, close) =>
          const AppGlassMenuRow(title: Text('选项一')),
    );

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-panel')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-panel')), findsNothing);
  });

  testWidgets('opens upward when the trigger is near the bottom', (
    tester,
  ) async {
    await _pumpMenu(
      tester,
      alignment: Alignment.bottomCenter,
      contentBuilder: (context, close) => SizedBox(
        height: 180,
        child: Column(
          children: <Widget>[
            const AppGlassMenuRow(title: Text('选项一')),
            for (var index = 0; index < 4; index++)
              const AppGlassMenuRow(title: Text('选项')),
          ],
        ),
      ),
      size: const Size(400, 600),
    );

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();

    final triggerRect = tester.getRect(find.byKey(const Key('menu-trigger')));
    final panelRect = tester.getRect(find.byKey(const Key('menu-panel')));
    expect(panelRect.top, lessThan(triggerRect.top));
  });

  testWidgets('long content scrolls inside the panel', (tester) async {
    await _pumpMenu(
      tester,
      maxHeight: 160,
      contentBuilder: (context, close) => Column(
        children: <Widget>[
          for (var index = 0; index < 20; index++)
            AppGlassMenuRow(title: Text('选项 $index')),
        ],
      ),
    );

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();

    final scrollableFinder = find.descendant(
      of: find.byKey(const Key('menu-panel')),
      matching: find.byType(Scrollable),
    );
    final scrollable = tester.state<ScrollableState>(scrollableFinder);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    await tester.drag(scrollableFinder, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, greaterThan(0));
  });

  testWidgets('near-edge trigger keeps the panel inside screen padding', (
    tester,
  ) async {
    await _pumpMenu(
      tester,
      alignment: Alignment.bottomRight,
      size: const Size(320, 600),
      triggerWidth: 48,
      contentBuilder: (context, close) =>
          const AppGlassMenuRow(title: Text('选项一')),
    );

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();

    final panelRect = tester.getRect(find.byKey(const Key('menu-panel')));
    expect(panelRect.left, greaterThanOrEqualTo(16));
    expect(panelRect.right, lessThanOrEqualTo(304));
  });

  testWidgets('flat mode keeps menu selection behavior', (tester) async {
    var tapped = false;
    await _pumpMenu(
      tester,
      flat: true,
      contentBuilder: (context, close) => AppGlassMenuRow(
        key: const Key('flat-menu-row'),
        title: const Text('扁平选项'),
        onTap: () {
          tapped = true;
          close();
        },
      ),
    );

    await tester.tap(find.byKey(const Key('menu-trigger')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('flat-menu-row')));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
    expect(find.byKey(const Key('menu-panel')), findsNothing);
  });

  testWidgets(
    'tapping trigger toggles closed and parent rebuilds refresh panel',
    (tester) async {
      var count = 0;
      await pumpWithProviders(
        tester,
        physicalSize: const Size(800, 600),
        theme: sakuraDesktopThemeData,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Center(
              child: AppGlassAnchoredMenu(
                panelKey: const Key('toggle-menu-panel'),
                triggerBuilder: (context, isOpen, toggle) => TextButton(
                  key: const Key('toggle-menu-trigger'),
                  onPressed: toggle,
                  child: Text(isOpen ? '关闭' : '打开'),
                ),
                contentBuilder: (context, close) => AppGlassMenuRow(
                  title: Text('计数 $count'),
                  onTap: () => setState(() => count++),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('toggle-menu-trigger')));
      await tester.pumpAndSettle();
      expect(find.text('计数 0'), findsOneWidget);

      await tester.tap(find.text('计数 0'));
      await tester.pumpAndSettle();
      expect(find.text('计数 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('toggle-menu-trigger')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('toggle-menu-panel')), findsNothing);
    },
  );

  testWidgets(
    'popover escape still dismisses after inner AppTextField unfocuses',
    (tester) async {
      await _pumpPopover(
        tester,
        triggerKey: const Key('popover-escape-trigger'),
        contentBuilder: (context, close) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const <Widget>[
            AppTextField(hintText: '搜索标签'),
            SizedBox(height: 12),
            Text('非焦点区域', key: Key('popover-non-focusable')),
          ],
        ),
      );

      await tester.tap(find.byKey(const Key('popover-escape-trigger')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('popover-non-focusable')), findsOneWidget);

      await tester.tap(find.byType(AppTextField));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('popover-non-focusable')));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('popover-non-focusable')), findsNothing);
    },
  );

  testWidgets(
    'dialog pushed from popover handles first escape and popover handles second',
    (tester) async {
      await _pumpPopover(
        tester,
        triggerKey: const Key('popover-dialog-trigger'),
        contentBuilder: (context, close) => TextButton(
          key: const Key('popover-open-dialog'),
          onPressed: () => showAppDialog<void>(
            context: context,
            builder: (_) => const AppDesktopDialog(
              width: 280,
              child: SizedBox(height: 80, child: Text('对话框内容')),
            ),
          ),
          child: const Text('打开弹窗'),
        ),
      );

      await tester.tap(find.byKey(const Key('popover-dialog-trigger')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('popover-open-dialog')), findsOneWidget);

      await tester.tap(find.byKey(const Key('popover-open-dialog')));
      await tester.pumpAndSettle();
      expect(find.byType(AppDesktopDialog), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AppDesktopDialog), findsNothing);
      expect(find.byKey(const Key('popover-open-dialog')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('popover-open-dialog')), findsNothing);
    },
  );

  testWidgets(
    'non-scrollable popover scrolls instead of overflowing in short viewport',
    (tester) async {
      await _pumpPopover(
        tester,
        size: const Size(800, 260),
        alignment: Alignment.topLeft,
        scrollable: false,
        triggerKey: const Key('short-viewport-trigger'),
        contentBuilder: (context, close) => const SizedBox(
          key: Key('short-viewport-tall-body'),
          height: 300,
          child: Align(alignment: Alignment.bottomCenter, child: Text('底部内容')),
        ),
      );

      await tester.tap(find.byKey(const Key('short-viewport-trigger')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('short-viewport-tall-body')), findsOneWidget);
      expect(tester.takeException(), isNull);
      final scrollable = tester.state<ScrollableState>(
        find.ancestor(
          of: find.byKey(const Key('short-viewport-tall-body')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
    },
  );

  testWidgets('扁平模式下弹层内容使用 LayoutBuilder 不触发 intrinsic 断言', (tester) async {
    await pumpWithProviders(
      tester,
      physicalSize: const Size(900, 700),
      theme: sakuraDesktopThemeData,
      wrap: (child) => AppSurfaceStyleScope(
        style: AppSurfaceStyle.flat,
        child: Scaffold(body: child),
      ),
      home: AppGlassFilterPopover(
        label: '筛选',
        scrollable: true,
        panelBuilder: (context) => LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            key: const Key('flat-layout-filter-content'),
            height: 240,
            child: Text('宽度 ${constraints.maxWidth.toStringAsFixed(0)}'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('筛选'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('flat-layout-filter-content')), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('flat-layout-filter-content')))
          .height,
      240,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'hover menu closes when pointer moves to adjacent trigger under wider upward panel',
    (tester) async {
      var speedOpen = false;
      var subtitleOpen = false;

      await pumpWithProviders(
        tester,
        physicalSize: const Size(800, 600),
        theme: sakuraDesktopThemeData,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 120, bottom: 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppGlassAnchoredMenu(
                    width: 144,
                    minWidth: 144,
                    maxWidth: 144,
                    estimatedHeight: 180,
                    gap: 8,
                    openOnHover: true,
                    panelKey: const Key('hover-speed-panel'),
                    triggerBuilder: (context, isOpen, toggle) {
                      speedOpen = isOpen;
                      return SizedBox(
                        key: const Key('hover-speed-trigger'),
                        width: 48,
                        height: 32,
                        child: Text(isOpen ? '倍速激活' : '倍速'),
                      );
                    },
                    contentBuilder: (context, close) =>
                        const AppGlassMenuRow(title: Text('1.0x')),
                  ),
                  AppGlassAnchoredMenu(
                    width: 200,
                    minWidth: 160,
                    maxWidth: 200,
                    estimatedHeight: 180,
                    gap: 8,
                    openOnHover: true,
                    panelKey: const Key('hover-subtitle-panel'),
                    triggerBuilder: (context, isOpen, toggle) {
                      subtitleOpen = isOpen;
                      return SizedBox(
                        key: const Key('hover-subtitle-trigger'),
                        width: 48,
                        height: 32,
                        child: Text(isOpen ? '字幕激活' : '字幕'),
                      );
                    },
                    contentBuilder: (context, close) =>
                        const AppGlassMenuRow(title: Text('中文字幕')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: Offset.zero);
      await tester.pump();

      final speedCenter = tester.getCenter(
        find.byKey(const Key('hover-speed-trigger')),
      );
      await gesture.moveTo(speedCenter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hover-speed-panel')), findsOneWidget);
      expect(speedOpen, isTrue);

      // Move upward across the gap into the speed panel: should stay open.
      final speedPanelCenter = tester.getCenter(
        find.byKey(const Key('hover-speed-panel')),
      );
      await gesture.moveTo(Offset(speedCenter.dx, speedCenter.dy - 18));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveTo(speedPanelCenter);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('hover-speed-panel')), findsOneWidget);
      expect(speedOpen, isTrue);

      // Move back to speed trigger, then horizontally onto adjacent subtitle trigger.
      await gesture.moveTo(speedCenter);
      await tester.pump();
      final subtitleCenter = tester.getCenter(
        find.byKey(const Key('hover-subtitle-trigger')),
      );
      await gesture.moveTo(subtitleCenter);
      // Keep moving slightly inside subtitle trigger to verify continuous hover
      // outside the speed bridge does not keep resetting the close timer.
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(subtitleCenter + const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('hover-speed-panel')), findsNothing);
      expect(speedOpen, isFalse);
      expect(find.byKey(const Key('hover-subtitle-panel')), findsOneWidget);
      expect(subtitleOpen, isTrue);
    },
  );
}

Future<void> _pumpPopover(
  WidgetTester tester, {
  required Key triggerKey,
  required Widget Function(BuildContext context, VoidCallback close)
  contentBuilder,
  Size size = const Size(800, 600),
  Alignment alignment = Alignment.center,
  bool scrollable = true,
}) {
  return pumpWithProviders(
    tester,
    physicalSize: size,
    theme: sakuraDesktopThemeData,
    home: Scaffold(
      body: Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AppGlassPopover(
            scrollable: scrollable,
            triggerBuilder: (context, toggle) => TextButton(
              key: triggerKey,
              onPressed: toggle,
              child: const Text('打开弹层'),
            ),
            contentBuilder: contentBuilder,
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpMenu(
  WidgetTester tester, {
  required AppGlassAnchoredMenuContentBuilder contentBuilder,
  Alignment alignment = Alignment.center,
  Size size = const Size(800, 600),
  double triggerWidth = 300,
  double? maxHeight,
  bool flat = false,
}) async {
  await pumpWithProviders(
    tester,
    physicalSize: size,
    theme: sakuraDesktopThemeData,
    wrap: flat
        ? (child) =>
              AppSurfaceStyleScope(style: AppSurfaceStyle.flat, child: child)
        : null,
    home: Scaffold(
      body: Align(
        alignment: alignment,
        child: SizedBox(
          width: triggerWidth,
          child: AppGlassAnchoredMenu(
            width: 240,
            estimatedHeight: 240,
            maxHeight: maxHeight,
            panelKey: const Key('menu-panel'),
            triggerBuilder: (context, isOpen, toggle) => AppInteractiveSurface(
              key: const Key('menu-trigger'),
              onTap: toggle,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('打开菜单'),
              ),
            ),
            contentBuilder: contentBuilder,
          ),
        ),
      ),
    ),
  );
}
