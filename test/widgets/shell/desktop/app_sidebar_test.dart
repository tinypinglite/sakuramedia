import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/app/providers/app_shell_providers.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/interaction/app_focus_ring.dart';
import 'package:sakuramedia/widgets/shell/desktop/app_sidebar.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';
import 'package:sakuramedia/widgets/shell/window/app_window_drag_area.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets('keeps the primary item selected for exact and nested paths', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await _pumpSidebar(tester, currentPath: '/desktop/library/movies');
      expect(find.byKey(const Key('sidebar-account-card')), findsOneWidget);
      expect(_isSelected(tester, 'movies'), isTrue);
      expect(_isSelected(tester, 'actors'), isFalse);

      await _pumpSidebar(
        tester,
        currentPath: '/desktop/library/movies/ABC-001',
      );
      expect(_isSelected(tester, 'movies'), isTrue);
      expect(_isSelected(tester, 'actors'), isFalse);

      await _pumpSidebar(
        tester,
        currentPath: '/desktop/library/movies-archive',
      );
      expect(_isSelected(tester, 'movies'), isFalse);
      expect(_isSelected(tester, 'actors'), isFalse);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('compact sidebar does not build the account card', (
    tester,
  ) async {
    var footerBuildCount = 0;
    final container = ProviderContainer(
      overrides: <Override>[
        appShellSidebarCollapsedProvider.overrideWith(_CollapsedSidebar.new),
      ],
    );
    addTearDown(container.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: sakuraDesktopThemeData,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Row(
                children: <Widget>[
                  AppSidebar(
                    currentPath: '/desktop/library/movies',
                    navItems: _navItems,
                    versionFooter: Builder(
                      builder: (_) {
                        footerBuildCount += 1;
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('sidebar-account-card'), skipOffstage: false),
        findsNothing,
      );
      expect(footerBuildCount, 0);
      // 导航区仍在 Offstage 内构建，展开时才能恢复滚动状态。
      expect(
        find.byKey(const Key('nav-group-movies'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('sidebar-header'), skipOffstage: false),
        findsOneWidget,
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('header drag area follows the desktop chrome policy', (
    tester,
  ) async {
    try {
      for (final platform in <TargetPlatform>[
        TargetPlatform.macOS,
        TargetPlatform.windows,
      ]) {
        await _pumpSidebar(
          tester,
          currentPath: '/desktop/library/movies',
          platform: platform,
        );
        expect(find.byType(AppWindowDragArea), findsOneWidget);
      }

      await _pumpSidebar(
        tester,
        currentPath: '/desktop/library/movies',
        platform: TargetPlatform.linux,
      );
      expect(find.byType(AppWindowDragArea), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('compact sidebar keeps the navigation scroll offset', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: sakuraDesktopThemeData,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Row(
                children: <Widget>[
                  AppSidebar(
                    currentPath: '/desktop/library/movies',
                    navItems: _manyNavItems,
                  ),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final scrollView = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      final controller = scrollView.controller!;
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      final offsetBefore = controller.offset;
      expect(offsetBefore, greaterThan(0));

      container.read(appShellSidebarCollapsedProvider.notifier).toggle();
      await tester.pump();
      container.read(appShellSidebarCollapsedProvider.notifier).toggle();
      await tester.pump();

      expect(controller.offset, offsetBefore);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('keyboard focus adds a visible focus indicator', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await _pumpSidebar(
        tester,
        currentPath: '/desktop/library/actors',
        platform: TargetPlatform.linux,
      );
      final itemFinder = find.byKey(const Key('nav-group-movies'));
      final focusRingFinder = find.descendant(
        of: itemFinder,
        matching: find.byType(AppFocusRing),
      );
      expect(tester.widget<AppFocusRing>(focusRingFinder).focused, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(tester.widget<AppFocusRing>(focusRingFinder).focused, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('renders a section header once for consecutive items', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await _pumpSidebar(tester, currentPath: '/desktop/library/movies');

      expect(find.byKey(const Key('sidebar-section-Browse')), findsOneWidget);
      expect(find.byKey(const Key('nav-group-movies')), findsOneWidget);
      expect(find.byKey(const Key('nav-group-actors')), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('renders notification badge, version slot, and logout callback', (
    tester,
  ) async {
    var logoutCount = 0;
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await pumpWithProviders(
        tester,
        home: Scaffold(
          body: Row(
            children: <Widget>[
              AppSidebar(
                currentPath: '/desktop/library/movies',
                navItems: const <AppNavItem>[
                  ..._navItems,
                  AppNavItem(
                    name: 'notifications',
                    label: 'Notifications',
                    path: '/desktop/activity/notifications',
                    icon: Icons.notifications_none_outlined,
                    sectionLabel: 'Manage',
                    badge: AppDrawerBadge.notifications,
                  ),
                ],
                unreadNotificationCount: 7,
                onLogout: () => logoutCount += 1,
                versionFooter: const Text(
                  'v1.0.0',
                  key: Key('sidebar-footer-slot'),
                ),
              ),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ),
        physicalSize: const Size(900, 700),
        theme: sakuraDesktopThemeData,
      );
      await tester.pump();

      expect(find.byKey(const Key('sidebar-item-badge')), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.byKey(const Key('sidebar-footer-slot')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sidebar-logout-button')));
      await tester.pump();
      expect(logoutCount, 1);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

Future<void> _pumpSidebar(
  WidgetTester tester, {
  required String currentPath,
  TargetPlatform platform = TargetPlatform.linux,
}) async {
  debugDefaultTargetPlatformOverride = platform;
  await pumpWithProviders(
    tester,
    home: Scaffold(
      body: Row(
        children: <Widget>[
          AppSidebar(currentPath: currentPath, navItems: _navItems),
          const Expanded(child: SizedBox.shrink()),
        ],
      ),
    ),
    physicalSize: const Size(900, 700),
    theme: sakuraDesktopThemeData,
  );
  await tester.pump();
}

bool _isSelected(WidgetTester tester, String groupId) {
  return tester
      .widget<AppSidebarItem>(find.byKey(Key('nav-group-$groupId')))
      .selected;
}

const List<AppNavItem> _navItems = <AppNavItem>[
  AppNavItem(
    name: 'movies',
    label: 'Movies',
    path: '/desktop/library/movies',
    icon: Icons.movie_outlined,
    sectionLabel: 'Browse',
  ),
  AppNavItem(
    name: 'actors',
    label: 'Actors',
    path: '/desktop/library/actors',
    icon: Icons.people_outline_rounded,
    sectionLabel: 'Browse',
  ),
];

final List<AppNavItem> _manyNavItems = List<AppNavItem>.generate(
  20,
  (index) => AppNavItem(
    name: 'group-$index',
    label: 'Group $index',
    path: '/desktop/library/group-$index',
    icon: Icons.movie_outlined,
    sectionLabel: 'Browse',
  ),
);

class _CollapsedSidebar extends AppShellSidebarCollapsed {
  @override
  bool build() => true;
}
