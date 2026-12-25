import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();

      expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
      expect(visibilityEvents, <bool>[true, false]);
    });

    testWidgets('double tap zooms in and resets without closing', (
      tester,
    ) async {
      await _pumpHostApp(tester);
      await _openFullscreen(tester);

      Future<void> doubleTap() async {
        await tester.tapAt(const Offset(400, 300));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(const Offset(400, 300));
        await tester.pumpAndSettle();
      }

      await doubleTap();
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
      expect(_currentZoomScale(tester), closeTo(2.5, 0.05));

      await doubleTap();
      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
      expect(_currentZoomScale(tester), closeTo(1.0, 0.01));
    });

    testWidgets('two-finger touch pinch opens fullscreen', (tester) async {
      await _pumpHostApp(tester);
      await _pinchOut(
        tester,
        tester.getCenter(find.byKey(const Key('thumb-image'))),
      );

      expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
    });

    testWidgets(
      'trackpad pinch opens fullscreen and mouse wheel toggles gallery paging lock',
      (tester) async {
        await _pumpHostApp(
          tester,
          galleryItems: <AppFullscreenImageItem>[
            AppFullscreenImageItem(imageProvider: MemoryImage(_k1x1Png)),
            AppFullscreenImageItem(imageProvider: MemoryImage(_k1x1Png)),
          ],
        );

        final center = tester.getCenter(find.byKey(const Key('thumb-image')));
        await tester.sendEventToBinding(
          PointerPanZoomStartEvent(pointer: 10, position: center),
        );
        await tester.sendEventToBinding(
          PointerPanZoomUpdateEvent(pointer: 10, position: center, scale: 1.2),
        );
        await tester.sendEventToBinding(
          PointerPanZoomEndEvent(pointer: 10, position: center),
        );
        await tester.pumpAndSettle();

        PageView pageView() => tester.widget<PageView>(find.byType(PageView));
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);
        expect(pageView().physics, isNull);

        await tester.sendEventToBinding(
          const PointerScrollEvent(
            position: Offset(400, 300),
            scrollDelta: Offset(0, -200),
            kind: PointerDeviceKind.mouse,
          ),
        );
        await tester.pump();
        expect(_currentZoomScale(tester), greaterThan(1.2));
        expect(pageView().physics, isA<NeverScrollableScrollPhysics>());

        await tester.sendEventToBinding(
          const PointerScrollEvent(
            position: Offset(400, 300),
            scrollDelta: Offset(0, 400),
            kind: PointerDeviceKind.mouse,
          ),
        );
        await tester.pump();
        expect(_currentZoomScale(tester), closeTo(1.0, 0.01));
        expect(pageView().physics, isNull);
      },
    );

    testWidgets(
      'two-finger pinch inside fullscreen zooms and locks paging for panning',
      (tester) async {
        final changedIndices = <int>[];
        await _pumpHostApp(
          tester,
          galleryItems: <AppFullscreenImageItem>[
            AppFullscreenImageItem(imageProvider: MemoryImage(_k1x1Png)),
            AppFullscreenImageItem(imageProvider: MemoryImage(_k1x1Png)),
          ],
          onImageIndexChanged: changedIndices.add,
        );
        await _openFullscreen(tester);

        await _pinchOut(tester, const Offset(400, 300));
        expect(_currentZoomScale(tester), greaterThan(1.2));

        final beforePan = _currentZoomTranslation(tester);
        await tester.dragFrom(const Offset(400, 300), const Offset(-100, 0));
        await tester.pumpAndSettle();
        expect(changedIndices, isEmpty);
        expect(_currentZoomTranslation(tester).dx, lessThan(beforePan.dx));
      },
    );

    testWidgets(
      'horizontal swipe flips gallery page and long press opens menu',
      (tester) async {
        final changedIndices = <int>[];
        int? menuIndex;
        await _pumpHostApp(
          tester,
          galleryItems: <AppFullscreenImageItem>[
            AppFullscreenImageItem(imageProvider: MemoryImage(_k1x1Png)),
            AppFullscreenImageItem(imageProvider: MemoryImage(_k1x1Png)),
          ],
          onImageIndexChanged: changedIndices.add,
          onImageMenuRequested: (index, _) => menuIndex = index,
        );

        await _openFullscreen(tester);
        await tester.dragFrom(const Offset(600, 300), const Offset(-500, 0));
        await tester.pumpAndSettle();
        expect(changedIndices, <int>[1]);

        await tester.longPressAt(const Offset(400, 300));
        await tester.pumpAndSettle();
        expect(menuIndex, 1);
      },
    );

    testWidgets(
      'Escape key closes inline bottom drawer first, then dismisses fullscreen',
      (tester) async {
        await _pumpHostApp(tester);
        await _openFullscreen(tester);

        final drawerFuture = AppImageFullscreenHost.showBottomDrawer<String>(
          context: tester.element(find.byKey(const Key('thumb-image'))),
          drawerKey: const Key('escape-inline-drawer'),
          heightFactor: 0.4,
          builder: (_, _) => const SizedBox(height: 80),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('escape-inline-drawer')), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(await drawerFuture, isNull);
        expect(find.byKey(const Key('escape-inline-drawer')), findsNothing);
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(kAppImageFullscreenOverlayKey), findsNothing);
      },
    );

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
                  of: find.byType(InteractiveViewer),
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

double _currentZoomScale(WidgetTester tester) {
  final viewer = tester.widget<InteractiveViewer>(
    find.byType(InteractiveViewer),
  );
  return viewer.transformationController!.value.getMaxScaleOnAxis();
}

Offset _currentZoomTranslation(WidgetTester tester) {
  final viewer = tester.widget<InteractiveViewer>(
    find.byType(InteractiveViewer),
  );
  final translation = viewer.transformationController!.value.getTranslation();
  return Offset(translation.x, translation.y);
}

Future<void> _pinchOut(WidgetTester tester, Offset center) async {
  final p1 = await tester.startGesture(
    center - const Offset(20, 0),
    pointer: 11,
    kind: PointerDeviceKind.touch,
  );
  final p2 = await tester.startGesture(
    center + const Offset(20, 0),
    pointer: 12,
    kind: PointerDeviceKind.touch,
  );
  await tester.pump();
  await p1.moveBy(const Offset(-25, 0));
  await p2.moveBy(const Offset(25, 0));
  await tester.pump();
  await p1.up();
  await p2.up();
  await tester.pumpAndSettle();
}

Future<void> _pumpHostApp(
  WidgetTester tester, {
  ValueChanged<bool>? onFullscreenChanged,
  List<AppFullscreenImageItem> galleryItems = const <AppFullscreenImageItem>[],
  ValueChanged<int>? onImageIndexChanged,
  void Function(int index, Offset globalPosition)? onImageMenuRequested,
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
                fullscreenGalleryItems: galleryItems,
                fullscreenImageKey: const Key('fullscreen-image'),
                onFullscreenImageIndexChanged: onImageIndexChanged,
                onFullscreenImageMenuRequested: onImageMenuRequested,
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
