import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';

void main() {
  testWidgets('title override updates and clears the app bar title', (
    tester,
  ) async {
    ValueNotifier<String?>? title;
    await _pumpShell(
      tester,
      title: 'Static title',
      child: Builder(
        builder: (context) {
          title = AppMobileSubpageTitle.read(context);
          return const SizedBox.expand();
        },
      ),
    );

    expect(title, isNotNull);
    title!.value = 'Loaded title';
    await tester.pump();
    expect(find.text('Loaded title'), findsOneWidget);

    title!.value = '   ';
    await tester.pump();
    expect(find.text('Static title'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-immersive subpage stays pinned and visible on scroll', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pumpShell(
      tester,
      autoHideAppBar: true,
      child: _longList(controller),
    );

    final topBar = find.byKey(const Key('mobile-subpage-topbar'));
    final title = find.byKey(const Key('mobile-subpage-title'));
    expect(topBar, findsOneWidget);
    expect(title, findsOneWidget);

    for (final offset in [200.0, 120.0, 0.0]) {
      controller.jumpTo(offset);
      await tester.pumpAndSettle();
      expect(topBar, findsOneWidget);
      expect(title, findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('immersive subpage fades overlay bar on scroll and restores', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pumpShell(
      tester,
      immersive: true,
      autoHideAppBar: true,
      child: _longList(controller),
    );

    final topBar = find.byKey(const Key('mobile-subpage-topbar'));
    final ignorePointerFinder = find
        .ancestor(of: topBar, matching: find.byType(IgnorePointer))
        .first;
    final opacityFinder = find
        .ancestor(of: topBar, matching: find.byType(AnimatedOpacity))
        .first;

    expect(topBar, findsOneWidget);
    expect(find.byKey(const Key('mobile-subpage-title')), findsNothing);
    expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isFalse);
    expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 1);

    controller.jumpTo(200);
    await tester.pumpAndSettle();
    expect(topBar, findsOneWidget);
    expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isTrue);
    expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0);

    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isFalse);
    expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TabBarView nested list keeps non-immersive bar pinned', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pumpShell(
      tester,
      autoHideAppBar: true,
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'A'),
                Tab(text: 'B'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _longList(controller, key: const Key('subpage-tab-a-list')),
                  const Center(child: Text('empty-b')),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final topBar = find.byKey(const Key('mobile-subpage-topbar'));
    final title = find.byKey(const Key('mobile-subpage-title'));
    controller.jumpTo(300);
    await tester.pumpAndSettle();
    expect(topBar, findsOneWidget);
    expect(title, findsOneWidget);

    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(topBar, findsOneWidget);
    expect(title, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back button and system back pop an existing route stack', (
    tester,
  ) async {
    final router = _buildRouter(initialLocation: '/home');
    addTearDown(router.dispose);
    await _pumpRouter(tester, router);

    await tester.tap(find.text('open-sub'));
    await tester.pumpAndSettle();
    expect(_currentPath(router), '/sub');

    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(_currentPath(router), '/home');

    await tester.tap(find.text('open-sub'));
    await tester.pumpAndSettle();
    expect(_currentPath(router), '/sub');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_currentPath(router), '/home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('deep-link back uses defaultLocation or prefers fallbackPath', (
    tester,
  ) async {
    final defaultRouter = _buildRouter(initialLocation: '/sub');
    addTearDown(defaultRouter.dispose);
    await _pumpRouter(tester, defaultRouter);

    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(_currentPath(defaultRouter), '/home');

    final fallbackRouter = _buildRouter(
      initialLocation: '/sub',
      fallbackPath: '/fallback',
    );
    addTearDown(fallbackRouter.dispose);
    await _pumpRouter(tester, fallbackRouter);

    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(_currentPath(fallbackRouter), '/fallback');
    expect(tester.takeException(), isNull);
  });

  testWidgets('back interceptor can block and then allow a pop', (
    tester,
  ) async {
    AppMobileSubpageBackInterceptorController? interceptor;
    final router = _buildRouter(
      initialLocation: '/home',
      onInterceptor: (controller) => interceptor = controller,
    );
    addTearDown(router.dispose);
    await _pumpRouter(tester, router);

    await tester.tap(find.text('open-sub'));
    await tester.pumpAndSettle();
    expect(interceptor, isNotNull);

    var calls = 0;
    var allowPop = false;
    Future<bool> handler() async {
      calls++;
      return allowPop;
    }

    interceptor!.attach(handler);
    interceptor!.setCanPop(false);
    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(_currentPath(router), '/sub');

    allowPop = true;
    interceptor!.setCanPop(true);
    await tester.tap(find.byKey(const Key('mobile-subpage-back-button')));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(_currentPath(router), '/home');
    expect(tester.takeException(), isNull);
  });

  test('back interceptor controller detaches and resets canPop', () async {
    final controller = AppMobileSubpageBackInterceptorController();
    addTearDown(controller.dispose);
    Future<bool> handler() async => false;

    expect(controller.canPop.value, isTrue);
    expect(await controller.shouldPop(), isTrue);

    controller.setCanPop(false);
    expect(controller.canPop.value, isTrue);

    controller.attach(handler);
    controller.setCanPop(false);
    expect(controller.canPop.value, isFalse);
    expect(await controller.shouldPop(), isFalse);

    controller.detach(handler);
    expect(controller.canPop.value, isTrue);
    expect(await controller.shouldPop(), isTrue);
  });
}

Widget _longList(
  ScrollController controller, {
  Key key = const Key('subpage-scroll'),
}) {
  return ListView.builder(
    key: key,
    controller: controller,
    itemCount: 60,
    itemBuilder: (_, _) => const SizedBox(height: 40),
  );
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required Widget child,
  String title = 'Subpage',
  String defaultLocation = '/home',
  bool immersive = false,
  bool autoHideAppBar = false,
}) {
  return _pump(
    tester,
    MaterialApp(
      theme: sakuraMobileThemeData,
      home: AppMobileSubpageShell(
        title: title,
        defaultLocation: defaultLocation,
        immersive: immersive,
        autoHideAppBar: autoHideAppBar,
        child: child,
      ),
    ),
  );
}

GoRouter _buildRouter({
  required String initialLocation,
  String? fallbackPath,
  ValueChanged<AppMobileSubpageBackInterceptorController?>? onInterceptor,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.push('/sub'),
              child: const Text('open-sub'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/fallback',
        builder: (context, state) =>
            const Scaffold(body: Text('fallback-page')),
      ),
      GoRoute(
        path: '/sub',
        builder: (context, state) => AppMobileSubpageShell(
          title: 'Subpage',
          defaultLocation: '/home',
          fallbackPath: fallbackPath,
          child: onInterceptor == null
              ? const SizedBox.expand()
              : Builder(
                  builder: (context) {
                    onInterceptor(
                      AppMobileSubpageBackInterceptor.maybeOf(context),
                    );
                    return const SizedBox.expand();
                  },
                ),
        ),
      ),
    ],
  );
}

Future<void> _pumpRouter(WidgetTester tester, GoRouter router) {
  return _pump(
    tester,
    MaterialApp.router(theme: sakuraMobileThemeData, routerConfig: router),
  );
}

String _currentPath(GoRouter router) =>
    router.routerDelegate.currentConfiguration.last.matchedLocation;

Future<void> _pump(WidgetTester tester, Widget app) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: app,
    ),
  );
  await tester.pumpAndSettle();
}
