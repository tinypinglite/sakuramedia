import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_tab_bar.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_shell.dart';
import 'package:sakuramedia/widgets/shell/mobile/mobile_overview_drawer.dart';
import 'package:sakuramedia/widgets/shell/shell_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';

void main() {
  testWidgets('tapping a destination invokes the optional callback', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: sakuraMobileThemeData,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), highContrast: true),
          child: AppMobileShell(
            currentPath: '/mobile/overview',
            currentIndex: 0,
            navItems: _navItems(),
            onDestinationSelected: selected.add,
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Movies'));
    expect(selected, <int>[1]);
  });

  testWidgets('tapping without a callback is a no-op outside GoRouter', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: sakuraMobileThemeData,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), highContrast: true),
          child: AppMobileShell(
            currentPath: '/mobile/overview',
            currentIndex: 0,
            navItems: _navItems(),
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Movies'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the flat destination order in the bottom bar', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: sakuraMobileThemeData,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), highContrast: true),
          child: AppMobileShell(
            currentPath: '/mobile/overview',
            currentIndex: 0,
            navItems: _navItems(),
            onDestinationSelected: selected.add,
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Actors'));
    await tester.tap(find.text('Movies'));
    expect(selected, <int>[2, 1]);
  });

  testWidgets('liquid navigation routes five destinations on a narrow screen', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      AppSurfaceRuntime.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          theme: sakuraMobileThemeData,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 760)),
            child: AppMobileShell(
              currentPath: '/mobile/overview',
              navItems: _fiveNavItems(),
              onDestinationSelected: selected.add,
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(AppGlassTabBar), findsOneWidget);
    await tester.tap(find.text('PornBox'));
    expect(selected, <int>[4]);
  });

  testWidgets('flat navigation keeps the same five-destination geometry', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      AppSurfaceStyleScope(
        style: AppSurfaceStyle.flat,
        child: MaterialApp(
          theme: sakuraMobileThemeData,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(320, 760)),
            child: AppMobileShell(
              currentPath: '/mobile/overview',
              navItems: _fiveNavItems(),
              onDestinationSelected: selected.add,
              child: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(AppGlassTabBar), findsOneWidget);
    await tester.tap(find.text('PornBox'));
    expect(selected, <int>[4]);
  });

  testWidgets(
    'mobile overview drawer renders unread badge, version slot, and logout',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      var logoutCount = 0;

      await pumpWithProviders(
        tester,
        home: Builder(
          builder: (hostContext) => AppMobileShell(
            currentPath: '/mobile/overview',
            currentIndex: 0,
            navItems: _navItems(),
            drawer: MobileOverviewDrawer(
              hostContext: hostContext,
              sections: const <AppDrawerSection>[
                AppDrawerSection(
                  id: 'home',
                  header: 'Home',
                  entries: <AppDrawerEntry>[
                    AppDrawerEntry(
                      key: 'notifications',
                      path: '/mobile/notifications',
                      label: 'Notifications',
                      icon: Icons.notifications_none_rounded,
                      badge: AppDrawerBadge.notifications,
                    ),
                  ],
                ),
              ],
              unreadNotificationCount: 12,
              onSelected: (_) {},
              onLogout: () => logoutCount += 1,
              versionFooter: const Text(
                'v1.0.0',
                key: Key('mobile-drawer-version-slot'),
              ),
            ),
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                child: const Text('Open drawer'),
              ),
            ),
          ),
        ),
        physicalSize: const Size(390, 844),
        theme: sakuraMobileThemeData,
      );

      await tester.tap(find.text('Open drawer'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('mobile-overview-drawer-notifications-badge')),
        findsOneWidget,
      );
      expect(find.text('12'), findsOneWidget);
      expect(
        find.byKey(const Key('mobile-drawer-version-slot')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('mobile-overview-drawer-logout')));
      await tester.pumpAndSettle();
      expect(logoutCount, 1);
    },
  );
}

List<AppNavItem> _navItems() {
  return <AppNavItem>[
    const AppNavItem(
      name: 'overview',
      label: 'Overview',
      path: '/mobile/overview',
      icon: Icons.space_dashboard_outlined,
    ),
    const AppNavItem(
      name: 'movies',
      label: 'Movies',
      path: '/mobile/library/movies',
      icon: Icons.movie_outlined,
    ),
    const AppNavItem(
      name: 'actors',
      label: 'Actors',
      path: '/mobile/library/actors',
      icon: Icons.people_outline_rounded,
    ),
  ];
}

List<AppNavItem> _fiveNavItems() {
  return <AppNavItem>[
    ..._navItems(),
    const AppNavItem(
      name: 'rankings',
      label: 'Rankings',
      path: '/mobile/rankings',
      icon: Icons.local_fire_department_outlined,
    ),
    const AppNavItem(
      name: 'pornbox',
      label: 'PornBox',
      path: '/mobile/pornbox',
      icon: Icons.video_library_outlined,
    ),
  ];
}
