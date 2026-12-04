import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/core/platform/app_platform.dart';
import 'package:sakuramedia/features/movies/pages/creator_movies_page.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/layout/surface/app_surface.dart';
import 'package:sakuramedia/widgets/shell/mobile/mobile_subpage_title.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('maker page fetches maker_name and forwards quick filters', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _moviesPage(<Map<String, dynamic>>[
        _movieJson(movieNumber: 'MKR-001', title: 'Studio Movie'),
      ]),
    );

    await _pumpCreatorPage(
      tester,
      bundle: bundle,
      kind: CreatorMoviesKind.maker,
      name: 'Studio/One',
      mobile: false,
    );

    expect(find.widgetWithText(MovieSummaryCard, 'MKR-001'), findsOneWidget);
    expect(find.text('厂商 · Studio/One'), findsOneWidget);
    expect(find.text('共 1 部'), findsOneWidget);
    final req = bundle.adapter.requests.firstWhere((r) => r.path == '/movies');
    expect(req.uri.queryParameters['maker_name'], 'Studio/One');
    expect(req.uri.queryParameters.containsKey('director_name'), isFalse);
  });

  testWidgets('director page fetches director_name and reports mobile title', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    bundle.adapter.enqueueJson(
      method: 'GET',
      path: '/movies',
      body: _moviesPage(<Map<String, dynamic>>[
        _movieJson(movieNumber: 'DIR-001', title: 'Director Movie'),
      ]),
    );
    final mobileTitle = ValueNotifier<String?>(null);
    addTearDown(mobileTitle.dispose);

    await _pumpCreatorPage(
      tester,
      bundle: bundle,
      kind: CreatorMoviesKind.director,
      name: 'Director Y',
      mobile: true,
      mobileTitle: mobileTitle,
    );

    expect(find.widgetWithText(MovieSummaryCard, 'DIR-001'), findsOneWidget);
    expect(mobileTitle.value, 'Director Y');
    final req = bundle.adapter.requests.firstWhere((r) => r.path == '/movies');
    expect(req.uri.queryParameters['director_name'], 'Director Y');
    expect(req.uri.queryParameters.containsKey('maker_name'), isFalse);
  });

  testWidgets('empty creator name renders empty fallback without api call', (
    tester,
  ) async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);

    await _pumpCreatorPage(
      tester,
      bundle: bundle,
      kind: CreatorMoviesKind.maker,
      name: '   ',
      mobile: false,
    );

    expect(find.text('未指定筛选名称'), findsOneWidget);
    expect(bundle.adapter.hitCount('GET', '/movies'), 0);
  });
}

Future<void> _pumpCreatorPage(
  WidgetTester tester, {
  required TestApiBundle bundle,
  required CreatorMoviesKind kind,
  required String name,
  required bool mobile,
  ValueNotifier<String?>? mobileTitle,
}) async {
  tester.view.physicalSize = mobile
      ? const Size(390, 844)
      : const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = GoRouter(
    initialLocation: kind == CreatorMoviesKind.maker
        ? AppPaths.movieMaker(makerName: name, mobile: mobile)
        : AppPaths.movieDirector(directorName: name, mobile: mobile),
    routes: <RouteBase>[
      GoRoute(
        path: '/:rest(.*)',
        builder: (context, state) {
          Widget page = CreatorMoviesContent(
            kind: kind,
            name: name,
            mobile: mobile,
          );
          if (mobileTitle != null) {
            page = AppMobileSubpageTitle(
              notifier: mobileTitle,
              child: page,
            );
          }
          return Scaffold(body: page);
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    AppSurfaceRuntime.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: ProviderScope(
        overrides: bundle.riverpodOverrides(),
        child: AppPlatformScope(
          platform: mobile ? AppPlatform.mobile : AppPlatform.desktop,
          child: MaterialApp.router(
            theme: mobile ? sakuraMobileThemeData : sakuraDesktopThemeData,
            locale: const Locale('zh'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
            routerConfig: router,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Map<String, dynamic> _moviesPage(List<Map<String, dynamic>> items) =>
    <String, dynamic>{
      'items': items,
      'page': 1,
      'page_size': 24,
      'total': items.length,
    };

Map<String, dynamic> _movieJson({
  required String movieNumber,
  required String title,
}) => <String, dynamic>{
  'id': 1,
  'movie_number': movieNumber,
  'title': title,
  'cover_image': null,
  'release_date': null,
  'duration_minutes': 120,
  'heat': 10,
  'is_subscribed': false,
  'can_play': true,
};
