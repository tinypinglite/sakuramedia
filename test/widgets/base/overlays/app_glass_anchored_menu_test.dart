import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';
import 'package:sakuramedia/widgets/base/interaction/app_interactive_surface.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/overlays/app_dialog.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_anchored_menu.dart';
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

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const Key('menu-panel')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    await tester.drag(
      find.byKey(const Key('menu-scroll')),
      const Offset(0, -120),
    );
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

  for (final style in <AppSurfaceStyle>[
    AppSurfaceStyle.liquid,
    AppSurfaceStyle.flat,
  ]) {
    testWidgets(
      'popover escape still dismisses after inner AppTextField unfocuses ($style)',
      (tester) async {
        await pumpWithProviders(
          tester,
          physicalSize: const Size(800, 600),
          theme: sakuraDesktopThemeData,
          wrap: (child) => AppSurfaceStyleScope(style: style, child: child),
          home: Scaffold(
            body: Center(
              child: AppGlassPopover(
                panelKey: const Key('popover-escape-panel'),
                triggerBuilder: (context, toggle) => TextButton(
                  key: const Key('popover-escape-trigger'),
                  onPressed: toggle,
                  child: const Text('打开弹层'),
                ),
                contentBuilder: (context, close) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const <Widget>[
                    AppTextField(hintText: '搜索标签'),
                    SizedBox(height: 12),
                    Text('非焦点区域', key: Key('popover-non-focusable')),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('popover-escape-trigger')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('popover-escape-panel')), findsOneWidget);

        await tester.tap(find.byType(AppTextField));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('popover-non-focusable')));
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('popover-escape-panel')), findsNothing);
      },
    );

    testWidgets(
      'dialog pushed from popover handles first escape and popover handles second ($style)',
      (tester) async {
        await pumpWithProviders(
          tester,
          physicalSize: const Size(800, 600),
          theme: sakuraDesktopThemeData,
          wrap: (child) => AppSurfaceStyleScope(style: style, child: child),
          home: Scaffold(
            body: Center(
              child: AppGlassPopover(
                panelKey: const Key('popover-dialog-panel'),
                triggerBuilder: (context, toggle) => TextButton(
                  key: const Key('popover-dialog-trigger'),
                  onPressed: toggle,
                  child: const Text('打开弹层'),
                ),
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
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('popover-dialog-trigger')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('popover-dialog-panel')), findsOneWidget);

        await tester.tap(find.byKey(const Key('popover-open-dialog')));
        await tester.pumpAndSettle();
        expect(find.byType(AppDesktopDialog), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(AppDesktopDialog), findsNothing);
        expect(find.byKey(const Key('popover-dialog-panel')), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('popover-dialog-panel')), findsNothing);
      },
    );

    testWidgets(
      'non-scrollable popover scrolls instead of overflowing in short viewport ($style)',
      (tester) async {
        await pumpWithProviders(
          tester,
          physicalSize: const Size(800, 260),
          theme: sakuraDesktopThemeData,
          wrap: (child) => AppSurfaceStyleScope(style: style, child: child),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AppGlassPopover(
                  panelKey: const Key('short-viewport-panel'),
                  scrollable: false,
                  triggerBuilder: (context, toggle) => TextButton(
                    key: const Key('short-viewport-trigger'),
                    onPressed: toggle,
                    child: const Text('打开弹层'),
                  ),
                  contentBuilder: (context, close) => const SizedBox(
                    key: Key('short-viewport-tall-body'),
                    height: 300,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Text('底部内容'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('short-viewport-trigger')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('short-viewport-panel')), findsOneWidget);
        expect(tester.takeException(), isNull);
        final scrollable = tester.state<ScrollableState>(
          find.descendant(
            of: find.byKey(const Key('short-viewport-panel')),
            matching: find.byType(Scrollable),
          ),
        );
        expect(scrollable.position.maxScrollExtent, greaterThan(0));
      },
    );
  }

  testWidgets(
    'liquid popover animates open and close while flat mode snaps immediately',
    (tester) async {
      Future<({int openFrames, int closeFrames})> measureMorph(
        AppSurfaceStyle style,
      ) async {
        await pumpWithProviders(
          tester,
          physicalSize: const Size(800, 600),
          theme: sakuraDesktopThemeData,
          wrap: (child) => AppSurfaceStyleScope(style: style, child: child),
          home: Scaffold(
            body: Center(
              child: AppGlassPopover(
                panelKey: Key('morph-panel-${style.name}'),
                triggerBuilder: (context, toggle) => TextButton(
                  key: Key('morph-trigger-${style.name}'),
                  onPressed: toggle,
                  child: const Text('打开弹层'),
                ),
                contentBuilder: (context, close) => TextButton(
                  key: Key('morph-close-${style.name}'),
                  onPressed: close,
                  child: const Text('关闭弹层'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(Key('morph-trigger-${style.name}')));
        await tester.pump();
        if (style == AppSurfaceStyle.liquid) {
          expect(find.byKey(Key('morph-panel-${style.name}')), findsNothing);
        } else {
          expect(find.byKey(Key('morph-panel-${style.name}')), findsOneWidget);
        }

        final openFrames = await tester.pumpAndSettle();
        expect(find.byKey(Key('morph-panel-${style.name}')), findsOneWidget);

        await tester.tap(find.byKey(Key('morph-close-${style.name}')));
        await tester.pump();
        if (style == AppSurfaceStyle.flat) {
          expect(find.byKey(Key('morph-panel-${style.name}')), findsNothing);
        }

        final closeFrames = await tester.pumpAndSettle();
        expect(find.byKey(Key('morph-panel-${style.name}')), findsNothing);
        return (openFrames: openFrames, closeFrames: closeFrames);
      }

      final liquid = await measureMorph(AppSurfaceStyle.liquid);
      final flat = await measureMorph(AppSurfaceStyle.flat);

      expect(liquid.openFrames, greaterThan(flat.openFrames));
      expect(liquid.closeFrames, greaterThan(flat.closeFrames));
    },
  );

  testWidgets('high-contrast liquid popover falls back to anchored menu', (
    tester,
  ) async {
    await pumpWithProviders(
      tester,
      physicalSize: const Size(800, 600),
      theme: sakuraDesktopThemeData,
      wrap: (child) => MediaQuery(
        data: const MediaQueryData(highContrast: true, size: Size(800, 600)),
        child: AppSurfaceStyleScope(
          style: AppSurfaceStyle.liquid,
          child: child,
        ),
      ),
      home: Scaffold(
        body: Center(
          child: AppGlassPopover(
            panelKey: const Key('high-contrast-popover-panel'),
            triggerBuilder: (context, toggle) => TextButton(
              key: const Key('high-contrast-popover-trigger'),
              onPressed: toggle,
              child: const Text('打开弹层'),
            ),
            contentBuilder: (context, close) => const Text('高对比度内容'),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('high-contrast-popover-trigger')));
    await tester.pump();
    expect(
      find.byKey(const Key('high-contrast-popover-panel')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(const Key('high-contrast-popover-panel')), findsNothing);
    await tester.pumpAndSettle();
  });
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
            scrollViewKey: const Key('menu-scroll'),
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
