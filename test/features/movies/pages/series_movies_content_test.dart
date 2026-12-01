import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/pages/series_movies_page.dart';
import 'package:sakuramedia/features/movies/widgets/movie_summary_card.dart';
import 'package:sakuramedia/widgets/base/forms/app_picker_layout.dart';
import 'package:sakuramedia/widgets/base/interaction/selection/app_selection_bottom_bar.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_list_header.dart';
import 'package:sakuramedia/widgets/shell/mobile/app_mobile_subpage_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

const _seriesId = 9;
const _pageSize = 24;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop batch action adds all selected movies to a target playlist',
    (tester) async {
      await _selectAndBatchAdd(
        tester,
        bundle,
        addBody: <String, dynamic>{
          'requested_count': 2,
          'updated_count': 2,
          'skipped_count': 0,
          'skipped': <dynamic>[],
        },
      );

      final firstRequest = bundle.adapter.requests.singleWhere(
        (request) => request.path == '/movies/by-series',
      );
      expect(firstRequest.body, <String, dynamic>{
        'series_id': _seriesId,
        'page': 1,
        'page_size': _pageSize,
      });
      final addRequest = bundle.adapter.requests.singleWhere(
        (request) => request.path == '/playlists/5/movies',
      );
      expect(addRequest.body, <String, dynamic>{
        'movie_numbers': <String>['ABC-001', 'ABC-002'],
      });
      expect(find.widgetWithText(AppGlassHeaderButton, '取消'), findsNothing);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'desktop batch action keeps skipped movies selected on partial success',
    (tester) async {
      await _selectAndBatchAdd(
        tester,
        bundle,
        addBody: <String, dynamic>{
          'requested_count': 2,
          'updated_count': 1,
          'skipped_count': 1,
          'skipped': <Map<String, dynamic>>[
            <String, dynamic>{
              'movie_number': 'ABC-002',
              'reason': 'movie_not_found',
            },
          ],
        },
      );

      expect(find.widgetWithText(AppGlassHeaderButton, '取消'), findsOneWidget);
      expect(find.text('已选 1 部'), findsOneWidget);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'desktop batch action keeps every movie selected when the request fails',
    (tester) async {
      await _selectAndBatchAdd(
        tester,
        bundle,
        addStatusCode: 500,
        addBody: <String, dynamic>{'detail': 'boom'},
      );

      expect(find.widgetWithText(AppGlassHeaderButton, '取消'), findsOneWidget);
      expect(find.text('已选 2 部'), findsOneWidget);
      await _drainToast(tester);
    },
  );

  testWidgets(
    'mobile series reports its title and long-presses into selection',
    (tester) async {
      _enqueueSeriesPage(
        bundle,
        movies: <Map<String, dynamic>>[
          _movie('ABC-001', seriesName: 'Series Mobile'),
        ],
      );

      final title = ValueNotifier<String?>(null);
      addTearDown(title.dispose);

      await _pumpSeriesContent(
        tester,
        bundle: bundle,
        mobile: true,
        hoistTitleToSubpageShell: true,
        wrap: (child) => Scaffold(
          body: AppMobileSubpageTitle(notifier: title, child: child),
        ),
      );

      expect(title.value, 'Series Mobile');

      await tester.longPress(find.widgetWithText(MovieSummaryCard, 'ABC-001'));
      await _pumpFrames(tester);

      expect(find.byTooltip('取消'), findsOneWidget);
      expect(find.byType(AppSelectionBottomBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _selectAndBatchAdd(
  WidgetTester tester,
  TestApiBundle bundle, {
  int addStatusCode = 200,
  required Map<String, dynamic> addBody,
}) async {
  bundle.adapter.setFallbackJson(
    method: 'GET',
    path: '/playlists',
    body: <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 5,
        'name': 'Later',
        'kind': 'custom',
        'description': '',
        'is_system': false,
        'is_mutable': true,
        'is_deletable': true,
        'movie_count': 0,
      },
      <String, dynamic>{
        'id': 6,
        'name': 'Recently played',
        'kind': 'recently_played',
        'description': '',
        'is_system': true,
        'is_mutable': false,
        'is_deletable': false,
        'movie_count': 3,
      },
    ],
  );
  bundle.adapter.enqueueJson(
    method: 'POST',
    path: '/playlists/5/movies',
    statusCode: addStatusCode,
    body: addBody,
  );
  _enqueueSeriesPage(
    bundle,
    movies: <Map<String, dynamic>>[
      _movie('ABC-001', seriesName: 'Series Alpha'),
      _movie('ABC-002', seriesName: 'Series Alpha'),
    ],
  );

  await _pumpSeriesContent(
    tester,
    bundle: bundle,
    mobile: false,
    initialSeriesName: 'Series Alpha',
  );
  await tester.tap(
    find.byKey(const Key('series-movies-enter-selection-button')),
  );
  await _pumpFrames(tester);
  await tester.tap(find.widgetWithText(MovieSummaryCard, 'ABC-001'));
  await tester.tap(find.widgetWithText(MovieSummaryCard, 'ABC-002'));
  await _pumpFrames(tester);
  await tester.tap(find.widgetWithText(AppGlassHeaderButton, '加入播放列表'));
  await _pumpFrames(tester);
  await tester.tap(find.widgetWithText(AppPickerIosRow, 'Later'));
  await _pumpFrames(tester);
}

Future<void> _pumpSeriesContent(
  WidgetTester tester, {
  required TestApiBundle bundle,
  required bool mobile,
  String? initialSeriesName,
  bool hoistTitleToSubpageShell = false,
  Widget Function(Widget child)? wrap,
}) async {
  await pumpWithProviders(
    tester,
    bundle: bundle,
    mobile: mobile,
    wrap: wrap,
    home: SeriesMoviesContent(
      seriesId: _seriesId,
      mobile: mobile,
      initialSeriesName: initialSeriesName,
      onMovieTap: (_, _) {},
      hoistTitleToSubpageShell: hoistTitleToSubpageShell,
    ),
  );
  await _pumpFrames(tester);
}

void _enqueueSeriesPage(
  TestApiBundle bundle, {
  required List<Map<String, dynamic>> movies,
}) {
  bundle.adapter.enqueueJson(
    method: 'POST',
    path: '/movies/by-series',
    body: <String, dynamic>{
      'items': movies,
      'page': 1,
      'page_size': _pageSize,
      'total': movies.length,
    },
  );
}

Map<String, dynamic> _movie(String movieNumber, {required String seriesName}) {
  return <String, dynamic>{
    'id': movieNumber.hashCode,
    'movie_number': movieNumber,
    'title': movieNumber,
    'series_id': _seriesId,
    'series_name': seriesName,
    'cover_image': null,
    'release_date': null,
    'duration_minutes': 120,
    'heat': 0,
    'is_subscribed': false,
    'can_play': true,
  };
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var index = 0; index < 10; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}
