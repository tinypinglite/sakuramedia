import 'package:flutter_test/flutter_test.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscription_dto.dart';
import 'package:sakuramedia/features/downloads/data/movie_subscriptions_api.dart';
import 'package:sakuramedia/l10n/app_localizations_zh.dart';

import '../../../support/test_api_bundle.dart';

void main() {
  test(
    'getSubscriptions encodes enums, trims search, and omits unset or blank search',
    () async {
      final bundle = await createTestApiBundle();
      addTearDown(bundle.dispose);
      final api = MovieSubscriptionsApi(apiClient: bundle.apiClient);

      for (var i = 0; i < 3; i++) {
        bundle.adapter.enqueueJson(
          method: 'GET',
          path: '/movie-subscriptions',
          body: <String, dynamic>{
            'items': const <Map<String, dynamic>>[],
            'page': 1,
            'page_size': 20,
            'total': 0,
          },
        );
      }

      await api.getSubscriptions();
      await api.getSubscriptions(
        page: 2,
        pageSize: 50,
        status: MovieSubscriptionStatus.exhausted,
        sort: MovieSubscriptionSort.attemptCountDesc,
        search: '  ABP-123  ',
      );
      // 空白 search 不应下发，避免把「全部」搜成空结果。
      await api.getSubscriptions(search: '   ');

      expect(bundle.adapter.requests[0].uri.queryParameters, <String, String>{
        'page': '1',
        'page_size': '20',
      });
      expect(bundle.adapter.requests[1].uri.queryParameters, <String, String>{
        'page': '2',
        'page_size': '50',
        'status': 'exhausted',
        'sort': 'attempt_count:desc',
        'search': 'ABP-123',
      });
      expect(
        bundle.adapter.requests[2].uri.queryParameters.containsKey('search'),
        isFalse,
      );
    },
  );

  test('resetSearches encodes movie_ids and status payloads', () async {
    final bundle = await createTestApiBundle();
    addTearDown(bundle.dispose);
    final api = MovieSubscriptionsApi(apiClient: bundle.apiClient);

    for (var i = 0; i < 3; i++) {
      bundle.adapter.enqueueJson(
        method: 'POST',
        path: '/movie-subscriptions/search/reset',
        body: <String, dynamic>{'reset_count': i + 1},
      );
    }

    final r0 = await api.resetSearches();
    final r1 = await api.resetSearches(movieIds: const <int>[10, 20]);
    final r2 = await api.resetSearches(status: MovieSubscriptionStatus.failed);

    expect(r0.resetCount, 1);
    expect(r1.resetCount, 2);
    expect(r2.resetCount, 3);
    expect(bundle.adapter.requests[0].body, isNull);
    expect(bundle.adapter.requests[1].body, <String, dynamic>{
      'movie_ids': <int>[10, 20],
    });
    expect(bundle.adapter.requests[2].body, <String, dynamic>{
      'status': 'failed',
    });
  });

  group('MovieSubscriptionListItemDto rules', () {
    final zh = AppLocalizationsZh();

    test('已导入但媒体被删除的 import_failed 行单独显示为媒体已删除', () {
      final removed = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
        'movie_number': 'A-3',
        'status': 'import_failed',
        'import_status': 'completed',
      });
      final failed = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
        'movie_number': 'A-4',
        'status': 'import_failed',
        'import_status': 'failed',
      });

      expect(removed.isImportedMediaRemoved, isTrue);
      expect(removed.displayStatusLabel(zh), '媒体已删除');
      expect(failed.isImportedMediaRemoved, isFalse);
      expect(failed.displayStatusLabel(zh), '导入失败');
    });

    test('仅 exhausted / failed / missing 状态允许重置查询', () {
      for (final status in const <String>['exhausted', 'failed', 'missing']) {
        final dto = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
          'movie_number': 'A-1',
          'status': status,
        });
        expect(dto.canResetSearch, isTrue, reason: status);
      }
      for (final status in const <String>[
        'pending',
        'downloading',
        'import_failed',
        'imported',
        'unknown_status',
      ]) {
        final dto = MovieSubscriptionListItemDto.fromJson(<String, dynamic>{
          'movie_number': 'A-2',
          'status': status,
        });
        expect(dto.canResetSearch, isFalse, reason: status);
      }
    });
  });
}
