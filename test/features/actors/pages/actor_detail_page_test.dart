import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakuramedia/features/actors/pages/actor_detail_page.dart';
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
      path: '/actors/1',
      body: const <String, dynamic>{
        'id': 1,
        'name': '三上悠亚',
        'alias_name': '',
        'profile_image': null,
        'is_subscribed': false,
        'movie_count': 2,
        'gender': 1,
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/actors/1/tags',
      body: const <dynamic>[],
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/movies',
      body: const <String, dynamic>{
        'items': <dynamic>[],
        'page': 1,
        'page_size': 24,
        'total': 0,
      },
    );
    bundle.adapter.setFallbackJson(
      method: 'GET',
      path: '/media-tags',
      body: const <dynamic>[],
    );
  });

  tearDown(() => bundle.dispose());

  testWidgets(
    'desktop year filter pill stays visible before lazy load and fetches actor years on open',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors/1/years',
        body: const <Map<String, dynamic>>[
          <String, dynamic>{'year': 2024, 'movie_count': 3},
          <String, dynamic>{'year': 2023, 'movie_count': 1},
        ],
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const ActorDetailContent(actorId: 1, mobile: false),
      );
      await tester.pumpAndSettle();

      final yearPill = find.byKey(const Key('movies-filter-pill-year'));
      expect(yearPill, findsOneWidget);
      expect(bundle.adapter.hitCount('GET', '/actors/1/years'), 0);

      await tester.tap(yearPill);
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('GET', '/actors/1/years'), 1);
      expect(find.text('2024(3)'), findsOneWidget);
      expect(find.text('2023(1)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop year filter pill hides after lazy load returns empty years',
    (tester) async {
      bundle.adapter.enqueueJson(
        method: 'GET',
        path: '/actors/1/years',
        body: const <dynamic>[],
      );

      await pumpWithProviders(
        tester,
        bundle: bundle,
        mobile: false,
        home: const ActorDetailContent(actorId: 1, mobile: false),
      );
      await tester.pumpAndSettle();

      final yearPill = find.byKey(const Key('movies-filter-pill-year'));
      expect(yearPill, findsOneWidget);

      await tester.tap(yearPill);
      await tester.pumpAndSettle();

      expect(bundle.adapter.hitCount('GET', '/actors/1/years'), 1);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('movies-filter-pill-year')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
