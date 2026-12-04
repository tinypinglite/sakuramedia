import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/movies/data/movie_filter_state.dart';
import 'package:sakuramedia/features/playlists/pages/playlist_detail_page.dart';
import 'package:sakuramedia/l10n/app_localizations.dart';
import 'package:sakuramedia/widgets/base/navigation/app_glass_filter_controls.dart';
import 'package:sakuramedia/widgets/base/overlays/app_glass_popover.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/pump_with_providers.dart';
import '../../../support/test_api_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestApiBundle bundle;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    bundle = await createTestApiBundle();
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/tags',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/media-tags',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/playlists/1/movies',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 24,
        'total': 0,
      },
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop multi-select inside 250ms debounce preserves all selected options',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/playlists/1',
        body: const <String, dynamic>{
          'id': 1,
          'name': '自定义列表',
          'kind': 'custom',
          'description': '',
          'movie_count': 0,
          'is_system': false,
          'is_mutable': true,
          'is_deletable': true,
          'is_smart': false,
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const PlaylistDetailContent(playlistId: 1, mobile: false),
      );
      await tester.pumpAndSettle();

      final statusPill = find.byKey(const Key('playlist-filter-pill-status'));
      final l10n = AppLocalizations.of(tester.element(statusPill));
      await tester.tap(statusPill);
      await tester.pumpAndSettle();

      await tester.tap(
        find.text(MovieStatusFilter.playable.labelWith(l10n)).last,
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(
        find.text(MovieStatusFilter.subscribed.labelWith(l10n)).last,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final lastReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/playlists/1/movies',
      );
      final statuses = lastReq.uri.queryParameters['statuses']?.split(',') ?? [];
      expect(statuses, containsAll(<String>['playable', 'subscribed']));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'smart playlist baseline suppresses saved secondary chips and restores saved status on pill reset',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/playlists/1',
        body: const <String, dynamic>{
          'id': 1,
          'name': '智能列表',
          'kind': 'smart',
          'description': '',
          'movie_count': 0,
          'is_system': false,
          'is_mutable': true,
          'is_deletable': true,
          'is_smart': true,
          'smart_filter': <String, dynamic>{
            'statuses': <String>['playable'],
            'status_match': 'or',
            'resolutions': <String>['1080P'],
          },
        },
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const PlaylistDetailContent(playlistId: 1, mobile: false),
      );
      await tester.pumpAndSettle();

      final statusPill = find.byKey(const Key('playlist-filter-pill-status'));
      final l10n = AppLocalizations.of(tester.element(statusPill));
      expect(find.byType(AppGlassActiveFilterBar), findsNothing);
      expect(find.text('1'), findsNothing);
      expect(find.text(l10n.baseFilterReset), findsNothing);

      // 临时追加筛选条件后应显示头部重置，点胶囊重置应恢复为已保存状态而非清空。
      await tester.tap(statusPill);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(MovieStatusFilter.subscribed.labelWith(l10n)).last,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.byType(AppGlassResetButton), findsOneWidget);

      await tester.tap(find.byType(AppGlassResetButton));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final lastReq = bundle.adapter.requests.lastWhere(
        (r) => r.path == '/playlists/1/movies',
      );
      expect(lastReq.uri.queryParameters['statuses'], 'playable');
      expect(lastReq.uri.queryParameters['resolutions'], '1080P');
      expect(tester.takeException(), isNull);
    },
  );
}
