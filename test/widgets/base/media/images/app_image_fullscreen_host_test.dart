import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/media/images/app_image_fullscreen.dart';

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
  group('AppImageFullscreenHost', () {
    testWidgets(
      'opens from AppPinchToFullscreenImage and closes via close button',
      (tester) async {
        final visibilityEvents = <bool>[];
        await _pumpHostApp(tester, onFullscreenChanged: visibilityEvents.add);

        await _openFullscreen(tester);
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
        expect(find.byKey(const Key('fullscreen-image')), findsOneWidget);
        expect(visibilityEvents, <bool>[true]);

        await tester.tap(find.byKey(kAppImageFullscreenCloseButtonKey));
        await tester.pumpAndSettle();

        expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
        expect(visibilityEvents, <bool>[true, false]);
      },
    );

    testWidgets('dismisses on overlay tap', (tester) async {
      final visibilityEvents = <bool>[];
      await _pumpHostApp(tester, onFullscreenChanged: visibilityEvents.add);

      await _openFullscreen(tester);
      await tester.tapAt(const Offset(120, 120));
      await tester.pumpAndSettle();

      expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
      expect(visibilityEvents, <bool>[true, false]);
    });

    testWidgets('resets on short drag and dismisses on downward swipe', (
      tester,
    ) async {
      final visibilityEvents = <bool>[];
      await _pumpHostApp(tester, onFullscreenChanged: visibilityEvents.add);

      await _openFullscreen(tester);

      // Short drag below threshold should snap back without dismissing.
      await tester.dragFrom(const Offset(200, 200), const Offset(0, 36));
      await tester.pumpAndSettle();
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);

      // Downward swipe beyond threshold should dismiss.
      await tester.dragFrom(const Offset(200, 200), const Offset(0, 160));
      await tester.pumpAndSettle();
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
      expect(visibilityEvents, <bool>[true, false]);
    });

    testWidgets('dismisses on back route pop', (tester) async {
      final visibilityEvents = <bool>[];
      await _pumpHostApp(tester, onFullscreenChanged: visibilityEvents.add);

      await _openFullscreen(tester);
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);

      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(handled, isTrue);
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
      expect(visibilityEvents, <bool>[true, false]);
    });

    testWidgets(
      'showBottomDrawer renders inside host Stack above a pushed root Navigator route',
      (tester) async {
        late BuildContext pushedRouteContext;
        await _pumpHostApp(tester);

        // Returns null when fullscreen is not active.
        expect(
          AppImageFullscreenHost.showBottomDrawer<String>(
            context: tester.element(find.byKey(const Key('thumb-image'))),
            builder: (_, _) => const SizedBox.shrink(),
          ),
          isNull,
        );

        // Open fullscreen, then push a root Navigator route behind the host overlay.
        await _openFullscreen(tester);
        final navigator = Navigator.of(
          tester.element(find.byKey(const Key('thumb-image'))),
          rootNavigator: true,
        );
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (routeContext) {
              pushedRouteContext = routeContext;
              return const Scaffold(
                body: SizedBox.expand(
                  child: ColoredBox(
                    key: Key('pushed-root-route-body'),
                    color: Colors.red,
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pushed-root-route-body')), findsOneWidget);

        final drawerFuture = AppImageFullscreenHost.showBottomDrawer<String>(
          context: pushedRouteContext,
          drawerKey: const Key('fullscreen-inline-drawer'),
          heightFactor: 0.4,
          builder: (context, close) => Center(
            child: TextButton(
              key: const Key('fullscreen-drawer-action'),
              onPressed: () => close('selected'),
              child: const Text('选择动作'),
            ),
          ),
        );
        expect(drawerFuture, isNotNull);
        await tester.pumpAndSettle();

        // Must live inside AppImageFullscreenHost's Stack, NOT inside Navigator.
        expect(
          find.descendant(
            of: find.byType(AppImageFullscreenHost),
            matching: find.byKey(const Key('fullscreen-inline-drawer')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(Navigator),
            matching: find.byKey(const Key('fullscreen-inline-drawer')),
          ),
          findsNothing,
        );

        // Must be hittable above both the pushed root route and fullscreen overlay.
        await tester.tap(find.byKey(const Key('fullscreen-drawer-action')));
        await tester.pumpAndSettle();
        expect(await drawerFuture, 'selected');
        expect(find.byKey(const Key('fullscreen-inline-drawer')), findsNothing);
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);

        // Tapping scrim closes an open drawer with null, leaving fullscreen open.
        final secondDrawer = AppImageFullscreenHost.showBottomDrawer<String>(
          context: pushedRouteContext,
          drawerKey: const Key('fullscreen-inline-drawer-2'),
          heightFactor: 0.4,
          builder: (_, _) => const SizedBox(height: 80),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('fullscreen-inline-drawer-2')),
          findsOneWidget,
        );

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(await secondDrawer, isNull);
        expect(
          find.byKey(const Key('fullscreen-inline-drawer-2')),
          findsNothing,
        );
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);

        await tester.tap(find.byKey(kAppImageFullscreenCloseButtonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
      },
    );

    testWidgets(
      'unmounting host while showBottomDrawer is open completes with null without defunct assertion',
      (tester) async {
        await _pumpHostApp(tester);
        await _openFullscreen(tester);

        final drawerFuture = AppImageFullscreenHost.showBottomDrawer<String>(
          context: tester.element(find.byKey(const Key('thumb-image'))),
          drawerKey: const Key('unmount-inline-drawer'),
          heightFactor: 0.4,
          builder: (_, _) => const SizedBox(height: 80),
        );
        expect(drawerFuture, isNotNull);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('unmount-inline-drawer')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(await drawerFuture, isNull);
      },
    );

    testWidgets(
      'downward swipe followed by horizontal swipe resets gallery translation immediately before pointer up',
      (tester) async {
        await _pumpHostApp(tester);
        await _openFullscreen(tester);

        Offset currentGalleryTranslation() {
          final transform = tester.widget<Transform>(
            find
                .ancestor(
                  of: find.byType(PhotoViewGallery),
                  matching: find.byType(Transform),
                )
                .first,
          );
          final translation = transform.transform.getTranslation();
          return Offset(translation.x, translation.y);
        }

        final gesture = await tester.startGesture(const Offset(200, 200));
        await gesture.moveBy(const Offset(0, 50));
        await tester.pump();
        expect(currentGalleryTranslation(), const Offset(0, 50));

        // Turn sideways so |dy| <= |dx| while pointer is still down.
        await gesture.moveBy(const Offset(80, 0));
        await tester.pump();
        expect(currentGalleryTranslation(), Offset.zero);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

Future<void> _pumpHostApp(
  WidgetTester tester, {
  ValueChanged<bool>? onFullscreenChanged,
}) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: sakuraDesktopThemeData,
        builder: (context, child) => AppImageFullscreenHost(child: child!),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 120,
              height: 120,
              child: AppPinchToFullscreenImage(
                imageProvider: MemoryImage(_k1x1Png),
                fullscreenImageKey: const Key('fullscreen-image'),
                onFullscreenChanged: onFullscreenChanged,
                child: const ColoredBox(
                  key: Key('thumb-image'),
                  color: Colors.blue,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _openFullscreen(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('thumb-image')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}
