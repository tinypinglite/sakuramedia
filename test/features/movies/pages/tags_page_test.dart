import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/pages/tags_page.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/routes/app_route_paths.dart';
import 'package:sakuramedia/routes/app_routes.dart';
import 'package:sakuramedia/theme.dart';
import 'package:sakuramedia/widgets/base/forms/app_text_field.dart';

import '../../../support/test_api_bundle.dart';

const _movieNumber = 'ABP-123';
const _detailText = 'movie-detail';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'keeps multi-tag selection across cancel edit, detail navigation, remove and clear',
    (tester) async {
      final (bundle, router) = await _pumpTagsPage(tester);

      await _toggleTag(tester, 1);
      await _toggleTag(tester, 2);
      await tester.tap(find.byKey(const Key('tags-browse-confirm')));
      await _pumpFrames(tester);

      expect(find.byKey(const Key('tags-summary-1')), findsOneWidget);
      expect(find.byKey(const Key('tags-summary-2')), findsOneWidget);
      expect(
        bundle.adapter.requests
            .firstWhere((request) => request.path == '/movies')
            .uri
            .queryParameters['tag_ids'],
        '1,2',
      );

      await tester.tap(find.byKey(const Key('tags-edit-selection')));
      await _pumpFrames(tester);
      await _toggleTag(tester, 3);
      await tester.tap(find.byKey(const Key('tags-browse-cancel')));
      await _pumpFrames(tester);

      expect(find.byKey(const Key('tags-summary-3')), findsNothing);
      expect(find.byKey(const Key('tags-summary-1')), findsOneWidget);
      expect(find.byKey(const Key('tags-summary-2')), findsOneWidget);

      await tester.tap(find.widgetWithText(MovieSummaryCard, _movieNumber));
      await _pumpFrames(tester);
      expect(find.text(_detailText), findsOneWidget);

      router.pop();
      await _pumpFrames(tester);

      await tester.tap(find.byKey(const Key('tags-summary-1')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('tags-summary-1')), findsNothing);
      expect(find.byKey(const Key('tags-summary-2')), findsOneWidget);

      await tester.tap(find.byKey(const Key('tags-summary-clear')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('tags-browse-confirm')), findsNothing);
      expect(find.byType(AppTextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('initialTagId loads matching tag movies directly', (
    tester,
  ) async {
    final (bundle, _) = await _pumpTagsPage(tester, initialTagId: 1);

    expect(
      bundle.adapter.requests
          .firstWhere((request) => request.path == '/movies')
          .uri
          .queryParameters['tag_ids'],
      '1',
    );
    expect(find.widgetWithText(MovieSummaryCard, _movieNumber), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<(TestApiBundle, GoRouter)> _pumpTagsPage(
  WidgetTester tester, {
  int? initialTagId,
}) async {
  final bundle = await createTestApiBundle();
  addTearDown(bundle.dispose);
  bundle.adapter.setFallbackJson(
    method: 'GET',
    path: '/tags',
    body: const <Map<String, dynamic>>[
      <String, dynamic>{'tag_id': 1, 'name': '标签一', 'movie_count': 30},
      <String, dynamic>{'tag_id': 2, 'name': '标签二', 'movie_count': 20},
      <String, dynamic>{'tag_id': 3, 'name': '标签三', 'movie_count': 10},
    ],
  );
  bundle.adapter.setFallbackJson(
    method: 'GET',
    path: '/movies',
    body: const <String, dynamic>{
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'movie_number': _movieNumber,
          'title': '影片 1',
          'cover_image': null,
          'release_date': null,
          'duration_minutes': 120,
          'is_subscribed': false,
          'can_play': true,
        },
      ],
      'page': 1,
      'page_size': 24,
      'total': 1,
    },
  );
  bundle.adapter.setFallbackJson(
    method: 'GET',
    path: '/taste-profile',
    body: const <String, dynamic>{
      'sample_movie_count': 0,
      'actresses': <dynamic>[],
      'tags': <dynamic>[],
    },
  );

  final router = GoRouter(
    initialLocation: desktopTagsPath,
    routes: <RouteBase>[
      GoRoute(
        path: desktopTagsPath,
        builder: (_, _) =>
            Scaffold(body: TagsPage(mobile: false, initialTagId: initialTagId)),
      ),
      GoRoute(
        path: AppPaths.movieDetail(_movieNumber, mobile: false),
        builder: (_, _) => const Scaffold(body: Text(_detailText)),
      ),
    ],
  );
  addTearDown(router.dispose);
  tester.view.physicalSize = const Size(1100, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: bundle.riverpodOverrides(),
      child: MaterialApp.router(
        theme: sakuraThemeData,
        locale: const Locale('zh'),
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        routerConfig: router,
      ),
    ),
  );
  await _pumpFrames(tester);
  return (bundle, router);
}

Future<void> _toggleTag(WidgetTester tester, int tagId) async {
  final tag = find.byKey(Key('tags-cloud-tag-$tagId'));
  await tester.ensureVisible(tag);
  await tester.tap(tag);
  await _pumpFrames(tester);
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 8; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
